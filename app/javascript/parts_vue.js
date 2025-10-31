/* eslint no-console: 0 */

import { createApp } from 'vue/dist/vue.esm-bundler';
import PrimeVue from 'primevue/config'
import SearchTable from './searchtablecomponent.vue'
import {Presetftdb} from './theme.js'

document.addEventListener('DOMContentLoaded', () => {
	const header = document.getElementById("header");
	const sideheader = document.getElementById("sideheader");
	const footer = document.getElementById("footer");

	const app = createApp({
		data() {
			return {
				heightOffset: this.getHeightOffset(),
			};
		},
		computed: {
			tableheight() {
				console.log("update");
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
				console.log("update");
				return header.clientHeight + (sideheader?.clientHeight || 0) + footer.clientHeight + 24;
			},
		},
	});
	app.component('search-table', SearchTable);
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
