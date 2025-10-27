/* eslint no-console: 0 */
// https://primevue.org/datatable/

import { createApp } from 'vue/dist/vue.esm-bundler';
import FileSaver from 'file-saver';
import { marked } from 'marked';
import PrimeVue from 'primevue/config'
import DataTable from 'primevue/datatable';
import Column from 'primevue/column';
import Aura from '@primeuix/themes/aura';
import IconField from 'primevue/iconfield';
import InputIcon from 'primevue/inputicon';
import InputText from 'primevue/inputtext';
import Button from 'primevue/button';
import Select from 'primevue/select';
import MultiSelect from 'primevue/multiselect';
import { FilterMatchMode } from '@primevue/core/api';
import { definePreset } from '@primeuix/themes';
import 'primeicons/primeicons.css'

document.addEventListener('DOMContentLoaded', () => {
	const app = createApp({
		data() {
			const url = new URL(window.location);
			const rowsPerPage = parseInt(getLocalStorage('parts_row_num', '20'));
			const app = document.getElementById('app');
			return {
				data: {content: [], totalElements: 0},
				pageOptions: {currentPage: 1, currentPerPage: rowsPerPage},
				sortOptions: JSON.parse(getLocalStorage("parts_sort", '[{"field": "year", "type": "asc"}]')),
				filters: {
					'global': {value: null, matchMode: FilterMatchMode.CONTAINS},
					'part_group.title': {value: null, matchMode: FilterMatchMode.CONTAINS},
					'current_number': {value: null, matchMode: FilterMatchMode.CONTAINS},
					'remarks': {value: null, matchMode: FilterMatchMode.CONTAINS},
					'part_group.remarks': {value: null, matchMode: FilterMatchMode.CONTAINS},
					'colors': {value: null, matchMode: FilterMatchMode.EQUALS},
					'bio': {value: null, matchMode: FilterMatchMode.EQUALS},
					'language': {value: null, matchMode: FilterMatchMode.EQUALS},
					'my_part.comment': {value: null, matchMode: FilterMatchMode.CONTAINS},
				},
				isLoading: true,
				lastSearchTerm: url.searchParams.get("keyword") || url.searchParams.get("fulltext")?.replace(/["]+/g, '') || "",
				category: parseInt(app.dataset.category) || undefined,
				myCommentOptions: [...document.querySelectorAll("#myCommentOptions option")].map(opt => opt.value),
				hidden_columns: getPartListHiddenColums(),
				colors: JSON.parse(app.dataset.colors),
				languages: JSON.parse(app.dataset.languages),
				tableHeight: `${window.innerHeight}px`,
				urlpath: app.dataset.urlpath,
			}
		},
		mounted() {
			if (!Array.isArray(this.sortOptions)) {
				this.sortOptions = [this.sortOptions];
			}
			if (Object.entries(this.hidden_columns).filter(e => e[1]).map(e => e[0]).some(e => this.sortOptions.map(opt => opt.field).includes(e))) {
				// reset to default sort column if field is not in columns
				this.sortOptions = [{field: "year", type: "desc"}];
			}
			// reset filters on start
			Object.keys(this.filters).forEach(key => {
				this.filters[key].value = null;
			});
			this.$refs.dt.d_first = 0;
			this.updateCatLinks();
			this.fetchDataTable();
			window.addEventListener("resize", () => this.tableHeight = `${window.innerHeight}px`);
		},
		updated() {
			$(".myComment").autocomplete({
				source: this.myCommentOptions
			});
			$(".myComment").removeClass("myComment"); // init only once
		},
		watch: {
			lastSearchTerm(oldSearch, newSearch) {
				this.updateCatLinks();
				this.fetchDataTable();
			},
		},
		methods: {
			fetchData(size, cb) {
				const url = new URL(window.location.href);
				url.pathname = "/parts"
				url.searchParams.append('searchtext', this.lastSearchTerm);
				url.searchParams.append('searchcolums', JSON.stringify(Object.entries(this.hidden_columns).filter(entry => !entry[1]).map(entry => entry[0]))); // only visible columns
				url.searchParams.append('page', this.pageOptions.currentPage);
				url.searchParams.append('size', size !== undefined ? size : this.pageOptions.currentPerPage);
				url.searchParams.append('sortBy', this.sortOptions.map(sort => sort.field).join(","));
				url.searchParams.append('sortAsc', this.sortOptions.map(sort => sort.type === "asc").join(","));
				url.searchParams.append('filters', JSON.stringify(this.getFilters()));
				url.searchParams.append('include_my_parts', true);
				if (this.category) {
					url.searchParams.append('category', this.category);
				}
				fetch(url.href, {headers: {'Accept': 'application/json'}}).then(response => response.json()).then(data => {
					data.content.forEach(part => part.part_group.category.full_title = this.categories[part.part_group.category.id].full_title);
					cb(data);
				}).catch(error => {
					console.error(error);
					cb(undefined, error);
				});
			},
			fetchDataTable() {
				this.isLoading = true;
				const searchTerm = this.lastSearchTerm;
				(async () => {
					if (!this.categories) {
						this.categories = await fetchCategories();
					}

					if (this.urlpath) {
						const url = new URL(window.location.href);
						url.pathname = this.urlpath;
						fetch(url.href, {headers: {'Accept': 'application/json'}}).then(response => response.json()).then(data => {
							data.forEach(part => part.part_group.category.full_title = this.categories[part.part_group.category.id].full_title);
							this.data.content = data;
							this.data.totalElements = data.length;
							this.isLoading = false;
						});
					} else {
						this.fetchData(undefined, (res, err) => {
							if (searchTerm === this.lastSearchTerm) {
								this.isLoading = false;
								this.data = res;
							}
						});
					}
				})();
			},
			isGrouping() {
				return Object.keys(this.sortOptions).length === 0;
			},
			updateCatLinks() {
				document.querySelectorAll(".catlink").forEach(catlink => {
					catlink.href = catlink.dataset.orighref + (this.lastSearchTerm ? ('&keyword=' + this.lastSearchTerm) : '');
				});
			},
			onPageChange(params) {
				this.pageOptions.currentPage = params.page+1;
				this.pageOptions.currentPerPage = params.rows;
				this.fetchDataTable();
			},
			getFilters() {
				return Object.entries(this.filters).reduce((acc, entry) => {
					if (entry[1].value) {
						acc[entry[0]] = entry[1].value;
					}
					return acc;
				}, {});
			},
			onFilterChange(params) {
				this.fetchDataTable();
			},
			onSortChange(params, fetchData) {
				this.sortOptions = params.multiSortMeta.map(sort => ({field: sort.field, type: sort.order === 1 ? 'asc' : sort.order === -1 ? 'desc' : undefined}));
				if (fetchData) {
					this.fetchDataTable();
				}
				window.localStorage.setItem('parts_sort', JSON.stringify(this.sortOptions));
			},
			toggleColumn(event) {
				const visible = event.value;
				Object.keys(this.hidden_columns).forEach(col => {
					this.hidden_columns[col] = !visible.includes(col);
				});
				this.fetchDataTable(); // we search on all visible fields, so update results if visible fields change
				window.localStorage.setItem('parts_hidden_columns', JSON.stringify(this.hidden_columns));
			},
			showPartsPopover(id) {
				showPartsPopover(id);
			},
			hidePartsPopover() {
				hidePartsPopover();
			},
			t(scope, options) {
				return i18n.t(scope, options);
			},
			getColorBg(color) {
				return COLOR_MAP[color]?.bg || color;
			},
			getColorFg(color) {
				return COLOR_MAP[color]?.fg || "#fff";
			},
			articleCountsChanged(event) {
				fetch('/my_parts', {method: 'POST', headers: {'Accept': 'application/json', 'Content-Type': 'application/json'}, body: JSON.stringify({my_part: {part_id: event.target.dataset.id, count: event.target.value}})}).catch(error => {
					alert("Failed to save!");
				});
			},
			mycommentChanged(event) {
				const comment = event.target.value;
				if (comment && !this.myCommentOptions.includes(comment)) {
					this.myCommentOptions.push(comment);
				}
				fetch('/my_parts', {method: 'POST', headers: {'Accept': 'application/json', 'Content-Type': 'application/json'}, body: JSON.stringify({my_part: {part_id: event.target.dataset.id, comment: comment}})}).catch(error => {
					alert("Failed to save!");
				});
			},
			formatMarkdown(s) {
				return s ? marked.parse(s) : s;
			},
			formatHistNumbers(histnums) {
				return formatHistNumbers(histnums);
			},
			exportCsv() {
				if (this.urlpath) {
					this.$refs.dt.exportCSV();
				} else {
					this.isLoading = true;
					this.fetchData(-1, (res, err) => {
						this.isLoading = false;
						this.$refs.dt.exportCSV({}, res.content);
					});
				}
			},
			csvExportFormat({data, field}) {
				switch (field) {
					case 'hist_numbers':
						return data.map(el => `${el.number || "-"} (${el.year})`).join(", ");
					case 'image':
						const url = new URL(window.location.href);
						url.pathname = data;
						return url.href;
					default:
						return String(data).replace(/"/g, '""')
				}
			},
		},
	});
	app.component('p-datatable', DataTable);
	app.component('p-column', Column);
	app.component('p-iconfield', IconField);
	app.component('p-inputicon', InputIcon);
	app.component('p-inputtext', InputText);
	app.component('p-button', Button);
	app.component('p-select', Select);
	app.component('p-multiselect', MultiSelect);
	const Presetftdb = definePreset(Aura, {
		semantic: {
			colorScheme: {
				light: {
					primary: {
						color: '#0071bc',
						//inverseColor: '#ed1c24',
						hoverColor: '{blue.500}',
						activeColor: '#0000ff'
					},
					highlight: {
						background: '{blue.50}',
						//focusBackground: '#0000ff',
						color: '{blue.950}',
						//focusColor: '#ffffff'
					}
				}
			}
		}
	});
	app.use(PrimeVue, {
		theme: {
			preset: Presetftdb,
			options: {
				darkModeSelector: false
			}
		}
	});
	app.mount('#app')
})
