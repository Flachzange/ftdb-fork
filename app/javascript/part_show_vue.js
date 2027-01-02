import { createApp } from 'vue/dist/vue.esm-bundler';
import FileSaver from 'file-saver';
import { marked } from 'marked';
import PrimeVue from 'primevue/config';
import Button from 'primevue/button';
import SearchTable from './searchtablecomponent.vue';
import {getLocalStorage, Presetftdb, i18n} from './common';

document.addEventListener('DOMContentLoaded', () => {
	const app = createApp({
		components: {
			'search-table': SearchTable
		},
		data() {
			return {
				mypartsloaded: false,
				partlisttable: undefined,
				variantstable: undefined,
				containedtable: undefined,
			};
		},
		mounted() {
			document.getElementById('masterData').open = getLocalStorage('masterdata-open', 'false') === 'true';
			$(".myComment").autocomplete({
				source: [...document.querySelectorAll("#myCommentOptions option")].map(opt => opt.value),
			});
			const articleCountsSingle = document.getElementById('my_part_single_count')?.value;
			if (articleCountsSingle !== undefined) {
				this.updateTotalArticleCounts(parseInt(articleCountsSingle));
			}
			this.partlisttable = this.$refs.partlisttable;
			this.variantstable = this.$refs.variantstable;
			this.containedtable = this.$refs.containedtable;
		},
		methods: {
			t(scope, options) {
				return i18n.t(scope, options);
			},
			mycommentChanged(event) {
				fetch('/my_parts', {method: 'POST', headers: {'X-CSRF-Token': document.querySelector('meta[name="csrf-token"]').content, 'Accept': 'application/json', 'Content-Type': 'application/json'}, body: JSON.stringify({my_part: {part_id: event.target.dataset.id, comment: event.target.value}})}).then(response => { if (!response.ok) throw new Error("Save failed"); }).catch(error => {
					alert("Failed to save!");
				});
			},
			myAmountChanged(event) {
				const articleCountsSingle = parseInt(event.target.value);
				fetch('/my_parts', {method: 'POST', headers: {'X-CSRF-Token': document.querySelector('meta[name="csrf-token"]').content, 'Accept': 'application/json', 'Content-Type': 'application/json'}, body: JSON.stringify({my_part: {part_id: event.target.dataset.id, count: articleCountsSingle}})}).then(response => { if (!response.ok) throw new Error("Save failed"); }).catch(error => {
					alert("Failed to save!");
				});
				this.updateTotalArticleCounts(articleCountsSingle);
			},
			updateTotalArticleCounts(articleCountsSingle) {
				const my_part_included_count = parseInt(document.getElementById('my_part_included_count').value);
				const articleCountsTotal = my_part_included_count + articleCountsSingle;
				document.getElementById('my_part_total_count').value = articleCountsTotal;
			},
			formatMarkdown(s) {
				return s ? marked.parse(s) : s;
			},
			matchMyParts() {
				this.isLoading = true;
				const url = new URL(window.location.href);
				url.pathname = `/my_parts`
				fetch(url.href, {headers: {'Accept': 'application/json'}}).then(response => response.json()).then(data => {
					this.partlisttable.data.content.forEach(part => {
						if (part.my_part === undefined) {
							part.my_part = {};
						}
						part.my_part.count = data.filter(mypart => mypart.id == part.id)[0]?.my_part.count || 0;
					});
					this.isLoading = false;
					this.mypartsloaded = true;
				});
			},
			partlistRowStyleClass(row) {
				if (this.mypartsloaded) {
					return [(row.my_part.count >= row.amount) ? 'partlistok' : 'partlistmissing'];
				}
			},
			rememberMasterData(event) {
				try {
					window.localStorage.setItem('masterdata-open', event.target.open);
				} catch(err) {
					console.error(err);
				}
			},
		},
	});
	app.component('p-button', Button);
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
