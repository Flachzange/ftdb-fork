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
					{ label: i18n.t('part.image'), field: 'image', sortable: false, hidden: hidden_columns['image'], width: '100px' },
					{ label: i18n.t('part.title'), field: 'part.part_group.title', hidden: hidden_columns['part_group.title'] },
					{ label: i18n.t('part.current_number'), field: 'part.current_number', type: 'number', hidden: hidden_columns['current_number'] },
					{ label: i18n.t('part.hist_numbers', { count: 2 }), field: 'part.hist_numbers', sortable: false, hidden: hidden_columns['hist_numbers'], formatFn: (artvar) => artvar.filter(el => el.number).map(el => `${el.number} (${el.year})`).join(", ") },
					{ label: i18n.t('part.remarks'), field: 'part.remarks', width: '50ch', hidden: hidden_columns['remarks']},
					{ label: i18n.t('part_group.remarks'), field: 'part.part_group.remarks', width: '50ch', hidden: hidden_columns['part_group.remarks']},
					{ label: i18n.t('part.weight'), field: 'part.part_group.weight', type: 'number', hidden: hidden_columns['part_group.weight'], formatFn: weight => weight?.toLocaleString() },
					{ label: i18n.t('part.colors'), field: 'colors' },
					{ label: i18n.t('part.language'), field: 'part.language', hidden: hidden_columns['language'], formatFn: lang => lang != null ? i18n.t(lang, {scope: "languages"}) : null  },
					{ label: i18n.t('part.articleCounts'), field: 'count', type: 'number' },
				],
				searchOptions: {
					enabled: true,
					placeholder: i18n.t('part.search.description'),
				},
				sortOptions: {field: 'part.current_number', type: 'asc'},
				myparts: {},
				articleCounts: JSON.parse(getLocalStorage('articleCounts', "{}")),
				fetchCount: 0,
			}
		},
		computed: {
			rows() {
				return Object.values(this.myparts).filter(mypart => mypart.part);
			},
			isLoading() {
				return this.fetchCount > 0
			},
		},
		created() {
			Object.entries(this.articleCounts).forEach(entry => {
				const [id, count] = entry;
				this.fetchPartslist(id, count, this.myparts, (inc) => {this.fetchCount+=inc});
			});
		},
		methods: {
			onCellClick(params) {
				window.location.pathname = "/ft-article/" + params.row.part.ftdb30TicketNumber;
			},
			downloadCsv() {
				csvConverter.json2csv(this.rows, (err, csv) => {
					if (err) {
						console.error(err);
					} else {
						const blob = new Blob([csv], {type: "text/plain;charset=utf-8"});
						saveAs(blob, "myparts_export.csv");
					}
				}, {expandArrayObjects: true, emptyFieldValue: ''});
			},
			onRowMouseover(params) {
				showPartsPopover(params.row.part.id);
			},
			onRowMouseleave(row, pageIndex) {
				hidePartsPopover();
			},
			fetchPartslist(id, count, myparts, incFetchCount) {
				incFetchCount(1);
				const url = new URL(window.location.href);
				url.pathname = "/parts/partlistFtdb30TicketNumber/" + id;
				fetch(url.href, {headers: {'Accept': 'application/json'}}).then(response => response.json()).then(data => {
					incFetchCount(-1);
					if (data.length === 0) {
						// Einzelteil
						if (!myparts[id]) {
							this.fetchPart(id, myparts, incFetchCount);
							myparts[id] = {count: count};
						} else {
							myparts[id].count += count;
						}
					} else {
						// Baukasten
						data.forEach(part => {
							if (!myparts[part.ftdb30TicketNumber]) {
								myparts[part.ftdb30TicketNumber] = {part: part, count: count*part.amount, image: part.image, colors: part.colors};
							} else {
								myparts[part.ftdb30TicketNumber].count += count*part.amount;
							}
						});
					}
				});
			},
			fetchPart(id, myparts, incFetchCount) {
				incFetchCount(1);
				const url = new URL(window.location.href);
				url.pathname = "ft-article/" + id;
				fetch(url.href, {headers: {'Accept': 'application/json'}}).then(response => response.json()).then(data => {
					incFetchCount(-1);
					myparts[id].part = data;
				});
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
		},
	});
	app.use(VueGoodTablePlugin);
	app.mount('#app')
})

