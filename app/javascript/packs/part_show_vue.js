import { createApp } from 'vue/dist/vue.esm-bundler';
import App from '../app.vue'
import VueGoodTablePlugin from 'vue-good-table-next';
import 'vue-good-table-next/dist/vue-good-table-next.css'
const csvConverter = require('json-2-csv');
import FileSaver from 'file-saver';

document.addEventListener('DOMContentLoaded', () => {
	const app = createApp({
		data() {
			return {
				part_list_columns: [
					{ field: 'icon', sortable: false },
					{ label: 'Aktuelle Nummer', field: 'item.current_number', type: 'number'},
					{ label: 'Name', field: 'item.title'},
					{ label: 'Farbe', field: 'item.colors', formatFn: (colors => colors.join("/")) },
					{ label: 'Anzahl', field: 'amount'},
				],
				variants_columns: [
					{ field: 'icon', sortable: false },
					{ label: 'Aktuelle Nummer', field: 'current_number', type: 'number'},
					{ label: 'Name', field: 'title'},
					{ label: 'Farbe', field: 'colors', formatFn: (colors => colors.join("/")) },
				],
				part_list_rows: [],
				variants_rows: [],
				searchOptions: {
					enabled: true,
				},
				part_list_sort: {field: 'item.current_number', type: 'asc'},
				variants_sort: {field: 'current_number', type: 'asc'},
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
			onPartListCellClick(params) {
				window.location.pathname = "/ticket/" + params.row.item.sfpartsid;
			},
			onVariantsCellClick(params) {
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
		},
	});
	app.use(VueGoodTablePlugin);
	app.mount('#app')
})
