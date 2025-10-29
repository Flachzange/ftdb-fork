/* eslint no-console: 0 */

import { createApp } from 'vue/dist/vue.esm-bundler';
import PrimeVue from 'primevue/config'
import SearchTable from './searchtablecomponent.vue'
import {Presetftdb} from './common.js'

document.addEventListener('DOMContentLoaded', () => {
	const app = createApp();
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
