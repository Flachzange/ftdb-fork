// Entry point for the build script in your package.json

window.$ = window.jQuery = require('jquery');
require("jquery-ui/ui/widgets/autocomplete");

import Rails from "@rails/ujs"

// Register Bootstrap's delegated navigation handlers once, on every page.
import 'bootstrap';

import 'select2';

import { getLocalStorage } from './common';

Rails.start();

const searchtable = getLocalStorage("dt-searchtable")
if (searchtable && !JSON.parse(searchtable)["filters"]["global"]) {
	console.warn("resetting dt-searchtable");
	window.localStorage.removeItem("dt-searchtable")
}

document.addEventListener('DOMContentLoaded', () => {
	$('select.select2').select2();
});

// Inline handlers would be blocked by a strict content security policy.
document.addEventListener('click', (event) => {
	if (event.target.closest('[data-reset-tables]')) {
		event.preventDefault();
		localStorage.clear();
		window.location.reload();
	} else if (event.target.closest('[data-history-back]') && history.length > 2) {
		event.preventDefault();
		history.back();
	}
});

const username = document.querySelector("body").dataset.user;
if (username) {
	setInterval(() => {
		// stay logged in
		fetch('/token_refresh');
	}, 10*60*1000);
}

// For rondo_form
import "./controllers";
