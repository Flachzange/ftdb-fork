/* eslint no-console: 0 */

import { createApp } from 'vue/dist/vue.esm-bundler';
import PrimeVue from 'primevue/config'
import SearchTable from './searchtablecomponent.vue'
import Button from 'primevue/button';
import {Presetftdb, i18n, getLocalStorage} from './common'

document.addEventListener('DOMContentLoaded', () => {
	const header = document.getElementById("header");
	const sideheader = document.getElementById("sideheader");
	const footer = document.getElementById("footer");

	const app = createApp({
		components: {
			'search-table': SearchTable,
			'p-button': Button,
		},
		data() {
			return {
				heightOffset: this.getHeightOffset(),
				fixedHeader: getLocalStorage('fixed_header', window.innerHeight < 720 ? 'false' : 'true') === 'true',
				partlist: {},
				variants: {},
			};
		},
		computed: {
			tableheight() {
				return `calc(100vh - ${this.heightOffset}px)`;
			},
		},
		created() {
			new ResizeObserver((entries) => {
				this.heightOffset = this.getHeightOffset();
			}).observe(sideheader);
		},
		methods: {
			getHeightOffset() {
				return header.clientHeight + (sideheader?.clientHeight || 0) + footer.clientHeight + 8;
			},
			toggleFixedHeader() {
				this.fixedHeader = !this.fixedHeader;
				window.localStorage.setItem('fixed_header', this.fixedHeader);
			},
			t(scope, options) {
				return i18n.t(scope, options);
			},
			onPartlistLoaded(data) {
				this.partlist = data;
			},
			onVariantsLoaded(data) {
				this.variants = data;
			},
			onRowExpand(event) {
				this.partlist = [];
				this.variants = [];
			},
		},
	});
	app.use(PrimeVue, {
		theme: {
			preset: Presetftdb,
			options: {
				darkModeSelector: false
			}
		}
	});
	app.mount("#app");
})
