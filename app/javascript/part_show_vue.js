import { createApp } from 'vue/dist/vue.esm-bundler';
import VueGoodTablePlugin from 'vue-good-table-next';
import 'vue-good-table-next/dist/vue-good-table-next.css'
const csvConverter = require('json-2-csv');
import FileSaver from 'file-saver';

document.addEventListener('DOMContentLoaded', () => {
	const app = createApp({
		data() {
			const hidden_columns = getPartListHiddenColums();
			const common_colums = [
				{ label: i18n.t('part.image'), field: 'image', sortable: false, hidden: hidden_columns['image'], width: '100px' },
				{ label: i18n.t('part.title'), field: 'part_group.title', hidden: hidden_columns['part_group.title'] },
				{ label: i18n.t('part.current_number'), field: 'current_number', type: 'number', hidden: hidden_columns['current_number'] },
				{ label: i18n.t('part.hist_numbers', { count: 2 }), field: 'hist_numbers', sortable: false, hidden: hidden_columns['hist_numbers'], formatFn: (artvar) => artvar.filter(el => el.number).map(el => `${el.number} (${el.year})`).join(", ") },
				{ label: i18n.t('part.remarks'), field: 'remarks', width: '50ch', hidden: hidden_columns['remarks']},
				{ label: i18n.t('part_group.remarks'), field: 'part_group.remarks', width: '50ch', hidden: hidden_columns['part_group.remarks']},
				{ label: i18n.t('part.weight'), field: 'part_group.weight', type: 'number', hidden: hidden_columns['part_group.weight'], formatFn: weight => weight?.toLocaleString() },
				{ label: i18n.t('part.colors'), field: 'colors', formatFn: (colors => colors.map(c => i18n.t(c, {scope: "colors"})).join("/")) },
				{ label: i18n.t('part.language'), field: 'language', hidden: hidden_columns['language'], formatFn: lang => lang != null ? i18n.t(lang, {scope: "languages"}) : null  },
			];
			return {
				part_list_columns: [
					...common_colums,
					{ label: i18n.t('part_list_entry.amount'), field: 'amount', type: 'number'},
				],
				variants_columns: common_colums,
				contained_columns: [
					{ label: i18n.t('part_list_entry.amount'), field: 'amount', type: 'number'},
					...common_colums,
				],
				part_list_rows: [],
				variants_rows: [],
				contained_rows: [],
				searchOptions: {
					enabled: true,
					placeholder: i18n.t('part.search.description'),
				},
				sortOptions: {field: 'current_number', type: 'asc'},
				contained_sortOptions: {field: 'amount', type: 'desc'},
			}
		},
		created() {
			this.fetchPartList();
			this.fetchVariants();
			this.fetchContained();
		},
		methods: {
			fetchPartList() {
				const url = new URL(window.location.href);
				url.pathname = `/parts/${document.getElementById('app').dataset.partid}/partlist`
				fetch(url.href, {headers: {'Accept': 'application/json'}}).then(response => response.json()).then(data => {
					this.part_list_rows = data;
				});
			},
			fetchVariants() {
				const url = new URL(window.location.href);
				url.pathname = `/parts/${document.getElementById('app').dataset.partid}/variants`
				fetch(url.href, {headers: {'Accept': 'application/json'}}).then(response => response.json()).then(data => {
					this.variants_rows = data;
				});
			},
			fetchContained() {
				const url = new URL(window.location.href);
				url.pathname = `/parts/${document.getElementById('app').dataset.partid}/contained`
				fetch(url.href, {headers: {'Accept': 'application/json'}}).then(response => response.json()).then(data => {
					this.contained_rows = data;
				});
			},
			onCellClick(params) {
				if (params.row.ftdb30TicketNumber) {
					window.location.pathname = "/ft-article/" + params.row.ftdb30TicketNumber;
				} else {
					window.location.pathname = "/parts/" + params.row.id;
				}
			},
			downloadCsv(rows, filename) {
				csvConverter.json2csv(rows, (err, csv) => {
					if (err) {
						console.error(err);
					} else {
						const blob = new Blob([csv], {type: "text/plain;charset=utf-8"});
						saveAs(blob, filename);
					}
				}, {expandArrayObjects: true, emptyFieldValue: ''});
			},
			downloadPartListCsv() {
				this.downloadCsv(this.part_list_rows, `partlist_${document.getElementById('app').dataset.parttitle}_export.csv`);
			},
			downloadVariantsCsv() {
				this.downloadCsv(this.variants_rows, `variants_${document.getElementById('app').dataset.parttitle}_export.csv`);
			},
			downloadContainedCsv() {
				this.downloadCsv(this.contained_rows, `contained_${document.getElementById('app').dataset.parttitle}_export.csv`);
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
