import { createApp } from 'vue/dist/vue.esm-bundler';
import App from '../app.vue'
import VueGoodTablePlugin from 'vue-good-table-next';
import 'vue-good-table-next/dist/vue-good-table-next.css'
const csvConverter = require('json-2-csv');
import FileSaver from 'file-saver';

document.addEventListener('DOMContentLoaded', () => {
	const app = createApp({
		data() {
			const hidden_columns = getPartListHiddenColums();
			const common_colums = [
				{ field: 'icon', sortable: false, hidden: hidden_columns['icon'] },
				{ label: 'Name', field: 'part_group.title', hidden: hidden_columns['part_group.title'] },
				{ label: 'Aktuelle Nummer', field: 'current_number', type: 'number', hidden: hidden_columns['current_number'] },
				{ label: 'Artikelnummern', field: 'hist_numbers', sortable: false, hidden: hidden_columns['hist_numbers'], formatFn: (artvar) => artvar.filter(el => el.number).map(el => `${el.number} (${el.year})`).join(", ") },
				{ label: 'Beschreibung', field: 'remarks', width: '50ch', hidden: hidden_columns['remarks']},
				{ label: 'Beschreibung (Gruppe)', field: 'part_group.remarks', width: '50ch', hidden: hidden_columns['part_group.remarks']},
				{ label: 'Gewicht (g)', field: 'part_group.weight', type: 'number', hidden: hidden_columns['part_group.weight'] },
				{ label: 'Farbe', field: 'colors', formatFn: (colors => colors.join("/")) },
				{ label: 'Sprache', field: 'language', hidden: hidden_columns['language'] },
			];
			return {
				part_list_columns: [
					...common_colums,
					{ label: 'Anzahl', field: 'amount'},
				],
				variants_columns: common_colums,
				part_list_rows: [],
				variants_rows: [],
				searchOptions: {
					enabled: true,
				},
				sortOptions: {field: 'current_number', type: 'asc'},
			}
		},
		created() {
			this.fetchPartList();
			this.fetchVariants();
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
			onCellClick(params) {
				window.location.pathname = "/ticket/" + params.row.sfpartsid;
			},
			downloadPartListCsv() {
				csvConverter.json2csv(this.part_list_rows, (err, csv) => {
					if (err) {
						console.error(err);
					} else {
						var blob = new Blob([csv], {type: "text/plain;charset=utf-8"});
						saveAs(blob, "parts_export.csv");
					}
				}, {expandArrayObjects: true, emptyFieldValue: ''});
			},
			downloadVariantsCsv() {
				csvConverter.json2csv(this.variants_rows, (err, csv) => {
					if (err) {
						console.error(err);
					} else {
						var blob = new Blob([csv], {type: "text/plain;charset=utf-8"});
						saveAs(blob, "variants_export.csv");
					}
				}, {expandArrayObjects: true, emptyFieldValue: ''});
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
