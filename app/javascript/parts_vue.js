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
			const heightoff = header.clientHeight + (sideheader?.clientHeight || 0) + footer.clientHeight + 24;
			return {
				tableheight: `calc(100vh - ${heightoff}px)`,
			};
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
