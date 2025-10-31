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
				windowHeight: window.innerHeight,
			};
		},
		computed: {
			tableheight() {
				let height = this.windowHeight - header.clientHeight - (sideheader?.clientHeight || 0) - footer.clientHeight - 24;
				if (height < 300) {
					height = 300;
				}
				return `${height}px`;
			},
		},
		created() {
			window.addEventListener("resize", () => {
				this.windowHeight = window.innerHeight;
			});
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
