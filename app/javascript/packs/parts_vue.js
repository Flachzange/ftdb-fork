/* eslint no-console: 0 */
// https://borisflesch.github.io/vue-good-table-next

import { createApp } from 'vue/dist/vue.esm-bundler';
import App from '../app.vue'
import VueGoodTablePlugin from 'vue-good-table-next';
import 'vue-good-table-next/dist/vue-good-table-next.css'
const csvConverter = require('json-2-csv');
import FileSaver from 'file-saver';

document.addEventListener('DOMContentLoaded', () => {
	const app = createApp({
		data() {
			const hidden_columns = {
				...{
					'hist_numbers': true,
					'remarks': true,
					'part_group.remarks': true,
					'remarks': true,
					'part_group.weight': true,
					'language': true,
				},
				...JSON.parse(window.localStorage.getItem('parts_hidden_columns') || "{}"),
			};
			return {
				columns: [
					{ label: 'Bild', field: 'icon',  sortable: false, hidden: hidden_columns['icon'] },
					{ label: 'Name', field: 'part_group.title', filterOptions: {enabled: true}, hidden: hidden_columns['part_group.title'] },
					{ label: 'Aktuelle Nummer', field: 'current_number', filterOptions: {enabled: true}, type: 'number', hidden: hidden_columns['current_number'] },
					{ label: 'Artikelnummern', field: 'hist_numbers', sortable: false, hidden: hidden_columns['hist_numbers'], formatFn: (artvar) => artvar.filter(el => el.number).map(el => `${el.number} (${el.year})`).join(", ") },
					{ label: 'Beschreibung', field: 'remarks', width: '50ch', filterOptions: {enabled: true}, hidden: hidden_columns['remarks']},
					{ label: 'Beschreibung (Gruppe)', field: 'part_group.remarks', width: '50ch', filterOptions: {enabled: true}, hidden: hidden_columns['part_group.remarks']},
					{ label: 'Gewicht (g)', field: 'part_group.weight', type: 'number', hidden: hidden_columns['part_group.weight'] },
					{ label: 'Farbe', field: 'color', sortable: false, formatFn: (colors => colors.join("/")), hidden: hidden_columns['color'] },
					{ label: 'Sprache', field: 'language', hidden: hidden_columns['language'] },
				],
				data: {content: [], totalElements: 0},
				searchOptions: {
					enabled: true,
				},
				paginationOptions: {
					enabled: true,
					perPage: 20,
					mode: 'pages',
					dropdownAllowAll: false,
					jumpFirstOrLast: true,
				},
				pageOptions: {currentPage: 1, currentPerPage: 20},
				sortOptions: {field: 'current_number', type: 'asc'},
				filters: [],
				isLoading: true,
				popoverShow: false,
				popoverContent: "",
				popoverTitle: "",
			}
		},
		created() {
			const rowpopover = document.querySelector('#rowpopover');
			this.popover = new Popover(rowpopover, {
				container: 'body',
				trigger: '',
				html: true,
				offset: [0, 20],
				title: () => this.popoverTitle,
				content: () => this.popoverContent,
			});

			document.addEventListener('mousemove', ({ clientX: x, clientY: y }) => {
				rowpopover.style.setProperty("left", `${x}px`);
				rowpopover.style.setProperty("top", `${y}px`);
				this.popover.update();
			});
		},
		mounted() {
			const url = new URL(window.location);
			this.$refs["part-table"].globalSearchTerm = url.searchParams.get("keyword") || url.searchParams.get("fulltext")?.replace(/["]+/g, '') || "";
			this.fetchDataTable(this.$refs["part-table"].globalSearchTerm);
		},
		methods: {
			fetchData(size, cb) {
				const url = new URL(window.location.href);
				url.pathname = "/parts"
				url.searchParams.append('searchtext', this.lastSearchTerm);
				url.searchParams.append('page', this.pageOptions.currentPage);
				url.searchParams.append('size', size !== undefined ? size : this.pageOptions.currentPerPage);
				url.searchParams.append('sortBy0', this.sortOptions.field);
				url.searchParams.append('sortAsc0', this.sortOptions.type === 'asc');
				url.searchParams.append('filters', JSON.stringify(this.filters));
				fetch(url.href, {headers: {'Accept': 'application/json'}}).then(response => response.json()).then(data => {
					cb(data);
				});
			},
			fetchDataTable(searchTerm) {
				this.isLoading = true;
				this.lastSearchTerm = searchTerm;
				this.fetchData(undefined, res => {
					this.isLoading = false;
					if (searchTerm === this.lastSearchTerm) {
						const contentByCat = res.content.reduce((acc,row) => {
							(acc[row.part_group.category.full_title] = acc[row.part_group.category.full_title] || []).push(row);
							return acc;
						}, {})
						const content = Object.keys(contentByCat).map((key) => ({
							mode: 'span',
							label: key,
							children: contentByCat[key].map(child => ({
								color: [child.color1, child.color2].filter(val => val),
								...child
								})
							),
						}));
						this.data = {...res, content: content};
					}
				});
			},
			search({searchTerm}) {
				this.pageOptions.currentPage = 1;
				this.fetchDataTable(searchTerm);
			},
			onPageChange(params) {
				this.pageOptions = params;
				this.fetchDataTable(this.lastSearchTerm);
			},
			onPerPageChange(params) {
				this.pageOptions = params;
				this.fetchDataTable(this.lastSearchTerm);
			},
			onSortChange(params) {
				this.sortOptions = params[0];
				this.fetchDataTable(this.lastSearchTerm);
			},
			onColumnFilter(params) {
				this.filters = params.columnFilters;
				this.fetchDataTable(this.lastSearchTerm);
			},
			toggleColumn(index, event) {
				this.columns[index].hidden = !this.columns[index].hidden;
				const hidden_columns = this.columns.reduce((acc, col) => {acc[col.field] = !!col.hidden; return acc;}, {});
				window.localStorage.setItem('parts_hidden_columns', JSON.stringify(hidden_columns));
			},
			onCellClick(params) {
				window.location.pathname = "/ticket/" + params.row.sfpartsid;
			},
			downloadCsv() {
				this.fetchData(-1, res => {
					csvConverter.json2csv(res.content, (err, csv) => {
						if (err) {
							console.error(err);
						} else {
							var blob = new Blob([csv], {type: "text/plain;charset=utf-8"});
							saveAs(blob, "parts_export.csv");
						}
					}, {expandArrayObjects: true, emptyFieldValue: '', keys: ['id', {field: 'current_number', title: 'number'}, {field: 'part_group.title', title: 'title'}, {field: 'part_group.category.full_title', title: 'category'}, 'year', 'color1', 'color2', 'language', 'remarks', {field: 'part_group.weight', title: 'weight'}, {field: 'part_group.remarks', title: 'remarks (Group)'}]});
				});
			},
			onRowMouseover(params) {
				this.popoverShow = true;
				const url = new URL(window.location.href);
				url.pathname = `/parts/${params.row.id}/overlay`
				this.popoverTitle = null;
				this.popoverContent = null;
				fetch(url.href).then(response => response.text()).then(data => {
					const parser = new DOMParser();
					const overlay = parser.parseFromString(data, "text/html");
					if (this.popoverShow && overlay.querySelector("#body")) {
						this.popoverTitle = overlay.querySelector("#title").innerHTML;
						this.popoverContent = overlay.querySelector("#body").innerHTML;
						this.popover.show();
					} else {
						this.popover.hide();
					}
				}).catch(error => {
					console.error("Failed to fetch", error);
					this.popover.hide();
				});
			},
			onRowMouseleave(row, pageIndex) {
				this.popoverShow = false;
				this.popover.hide();
			},
		},
	});
	app.use(VueGoodTablePlugin);
	app.mount('#app')
})
