/* eslint no-console: 0 */
// https://borisflesch.github.io/vue-good-table-next

import { createApp } from 'vue/dist/vue.esm-bundler';
import VueGoodTablePlugin from 'vue-good-table-next';
import 'vue-good-table-next/dist/vue-good-table-next.css'
const csvConverter = require('json-2-csv');
import FileSaver from 'file-saver';

document.addEventListener('DOMContentLoaded', () => {
	const app = createApp({
		data() {
			const hidden_columns = getPartListHiddenColums();
			return {
				columns: [
					{ label: i18n.t('part.image'), field: 'image',  sortable: false, hidden: hidden_columns['image'] },
					{ label: i18n.t('part.title'), field: 'part_group.title', filterOptions: {enabled: true}, hidden: hidden_columns['part_group.title'] },
					{ label: i18n.t('part.current_number'), field: 'current_number', filterOptions: {enabled: true}, type: 'number', hidden: hidden_columns['current_number'] },
					{ label: i18n.t('part.hist_numbers', { count: 2 }), field: 'hist_numbers', sortable: false, hidden: hidden_columns['hist_numbers'], formatFn: (artvar) => artvar.filter(el => el.number).map(el => `${el.number} (${el.year})`).join(", ") },
					{ label: i18n.t('part.remarks'), field: 'remarks', width: '50ch', filterOptions: {enabled: true}, hidden: hidden_columns['remarks']},
					{ label: i18n.t('part_group.remarks'), field: 'part_group.remarks', width: '50ch', filterOptions: {enabled: true}, hidden: hidden_columns['part_group.remarks']},
					{ label: i18n.t('part.weight'), field: 'part_group.weight', type: 'number', hidden: hidden_columns['part_group.weight'] },
					{ label: i18n.t('part.colors'), field: 'color', sortable: false, formatFn: (colors => colors.map(c => i18n.t(c, {scope: "colors"})).join("/")), hidden: hidden_columns['color'] },
					{ label: i18n.t('part.language'), field: 'language', hidden: hidden_columns['language'], formatFn: lang => lang != null ? i18n.t(lang, {scope: "languages"}) : null },
				],
				data: {content: [], totalElements: 0},
				searchOptions: {
					enabled: true,
					placeholder: i18n.t('part.search.description'),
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
			}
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
				window.location.pathname = "/ft-article/" + params.row.ftdb30TicketNumber;
			},
			downloadCsv() {
				this.fetchData(-1, res => {
					csvConverter.json2csv(res.content, (err, csv) => {
						if (err) {
							console.error(err);
						} else {
							const blob = new Blob([csv], {type: "text/plain;charset=utf-8"});
							saveAs(blob, "parts_export.csv");
						}
					}, {expandArrayObjects: true, emptyFieldValue: '', keys: ['id', {field: 'current_number', title: 'number'}, {field: 'part_group.title', title: 'title'}, {field: 'part_group.category.full_title', title: 'category'}, 'year', 'color1', 'color2', 'language', 'remarks', {field: 'part_group.weight', title: 'weight'}, {field: 'part_group.remarks', title: 'remarks (Group)'}]});
				});
			},
			onRowMouseover(params) {
				showPartsPopover(params.row.id);
			},
			onRowMouseleave(row, pageIndex) {
				hidePartsPopover();
			},
		},
	});
	app.use(VueGoodTablePlugin);
	app.mount('#app')
})
