import { createApp } from 'vue/dist/vue.esm-bundler';
import VueGoodTablePlugin from 'vue-good-table-next';
import 'vue-good-table-next/dist/vue-good-table-next.css'
const csvConverter = require('json-2-csv');
import FileSaver from 'file-saver';
import { marked } from 'marked';

document.addEventListener('DOMContentLoaded', () => {
	const app = createApp({
		data() {
			const hidden_columns = getPartListHiddenColums();
			const rowsPerPage = parseInt(getLocalStorage('parts_row_num', '20'));
			return {
				rows: [],
				columns: [
					{ label: i18n.t('part.image'), field: 'image', sortable: false, hidden: hidden_columns['image'], width: '100px' },
					{ label: i18n.t('part.title'), field: 'part_group.title', hidden: hidden_columns['part_group.title'] },
					{ label: i18n.t('part.current_number'), field: 'current_number', type: 'number', hidden: hidden_columns['current_number'] },
					{ label: i18n.t('part.hist_numbers', { count: 2 }), field: 'hist_numbers', sortable: false, hidden: hidden_columns['hist_numbers'], formatFn: (artvar) => artvar.map(el => `${el.number || "-"} (${el.year})`).join(", ") },
					{ label: i18n.t('part.year'), field: 'year', type: 'number', hidden: hidden_columns['year'] },
					{ label: i18n.t('part.remarks'), field: 'remarks', width: '50ch', hidden: hidden_columns['remarks']},
					{ label: i18n.t('part_group.remarks'), field: 'part_group.remarks', width: '50ch', hidden: hidden_columns['part_group.remarks']},
					{ label: i18n.t('part.weight'), field: 'part_group.weight', type: 'number', hidden: hidden_columns['part_group.weight'], formatFn: weight => weight?.toLocaleString() },
					{ label: i18n.t('part.length'), field: 'part_group.length', type: 'number', hidden: hidden_columns['part_group.length'], formatFn: length => length?.toLocaleString() },
					{ label: i18n.t('part.colors'), field: 'colors' },
					{ label: i18n.t('part.language'), field: 'language', hidden: hidden_columns['language'], formatFn: lang => lang != null ? i18n.t(lang, {scope: "languages"}) : null  },
					{ label: i18n.t('part.articleCounts'), field: 'my_part.count', type: 'number' },
					{ label: i18n.t('part.mycomment'), field: 'my_part.comment' },
				],
				searchOptions: {
					enabled: true,
					placeholder: i18n.t('part.search.description'),
				},
				sortOptions: {field: 'current_number', type: 'asc'},
				myparts: {},
				isLoading: true,
				paginationOptions: {
					enabled: true,
					perPage: rowsPerPage,
					mode: 'pages',
					dropdownAllowAll: false,
					jumpFirstOrLast: true,
					perPageDropdown: [10, 20, 50, 100],
				},
				myCommentOptions: [...document.querySelectorAll("#myCommentOptions option")].map(opt => opt.value),
			}
		},
		created() {
			const url = new URL(window.location.href);
			url.pathname = `/my_parts`
			fetch(url.href, {headers: {'Accept': 'application/json'}}).then(response => response.json()).then(data => {
				const contentByCat = data.reduce((acc,row) => {
					(acc[row.part_group.category.full_title] = acc[row.part_group.category.full_title] || []).push(row);
					return acc;
				}, {})
				const content = Object.keys(contentByCat).map((key) => ({
					mode: 'span',
					label: key,
					children: contentByCat[key],
				}));
				this.rows = content;
				this.isLoading = false;
			});
		},
		updated() {
			$(".myComment").autocomplete({
				source: this.myCommentOptions
			});
			$(".myComment").removeClass("myComment"); // init only once
		},
		methods: {
			toggleColumn(index, event) {
				this.columns[index].hidden = !this.columns[index].hidden;
				const hidden_columns = this.columns.reduce((acc, col) => {acc[col.field] = !!col.hidden; return acc;}, {});
				window.localStorage.setItem('parts_hidden_columns', JSON.stringify(hidden_columns));
			},
			downloadCsv() {
				csvConverter.json2csv(this.rows, (err, csv) => {
					if (err) {
						console.error(err);
					} else {
						const blob = new Blob([csv], {type: "text/plain;charset=utf-8"});
						saveAs(blob, "myparts_export.csv");
					}
				}, {expandArrayObjects: true, emptyFieldValue: '', keys: ['id', {field: 'current_number', title: 'number'}, {field: 'part_group.title', title: 'title'}, {field: 'part_group.category.full_title', title: 'category'}, 'year', 'color1', 'color2', 'color3', 'language', 'remarks', {field: 'part_group.weight', title: 'weight'}, {field: 'part_group.length', title: 'length'}, {field: 'part_group.remarks', title: 'remarks (Group)'}, {field: 'my_part.count', title: 'count'}]});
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
			onPerPageChange(params) {
				window.localStorage.setItem('parts_row_num', params.currentPerPage);
			},
			mycommentChanged(event) {
				fetch('/my_parts', {method: 'POST', headers: {'Accept': 'application/json', 'Content-Type': 'application/json'}, body: JSON.stringify({my_part: {part_id: event.target.dataset.id, comment: event.target.value}})}).catch(error => {
					alert("Failed to save!");
				});
			},
			formatMarkdown(s) {
				return s ? marked.parse(s) : s;
			},
		},
	});
	app.use(VueGoodTablePlugin);
	app.mount('#app')
})

