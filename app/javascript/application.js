// Entry point for the build script in your package.json

import Rails from "@rails/ujs"
import * as ActiveStorage from "@rails/activestorage"
import "./channels"

require("@popperjs/core")
import { Popover, Collapse } from 'bootstrap';

import { I18n } from "i18n-js";
import translations from "./translations.json";

// https://www.npmjs.com/package/i18n-js
window.Collapse = Collapse;
window.i18n = new I18n(translations);
window.i18n.locale = document.querySelector("body").dataset.locale;
window.i18n.missingBehavior = "guess";

Rails.start()
ActiveStorage.start()

window.getLocalStorage = (key, defaultValue) => {
	try {
		return window.localStorage.getItem(key) || defaultValue;
	} catch(err) {
		console.error(err);
	}
	return defaultValue;
}

window.getPartListHiddenColums = () => {
	return {
		...{
			'hist_numbers': true,
			'remarks': true,
			'part_group.remarks': true,
			'remarks': true,
			'part_group.weight': true,
			'language': true,
		},
		...JSON.parse(getLocalStorage('parts_hidden_columns', "{}")),
	};
}

let partsPopoverShow = false;
let partsPopoverContent;
let partsPopoverTitle;
let partsPopover;

window.showPartsPopover = (id) => {
	partsPopoverShow = true;
	const url = new URL(window.location.href);
	url.pathname = `/parts/${id}/overlay`
	partsPopoverTitle = null;
	partsPopoverContent = null;
	fetch(url.href, {cache: "force-cache"}).then(response => response.text()).then(data => {
		const parser = new DOMParser();
		const overlay = parser.parseFromString(data, "text/html");
		if (partsPopoverShow && overlay.querySelector("#body")) {
			partsPopoverTitle = overlay.querySelector("#title").innerHTML;
			partsPopoverContent = overlay.querySelector("#body").innerHTML;
			partsPopover.show();
		} else {
			hidePartsPopover();
		}
	}).catch(error => {
		console.error("Failed to fetch", error);
		hidePartsPopover();
	});
};

window.hidePartsPopover = () => {
	partsPopoverShow = false;
	partsPopover.hide();
};

document.addEventListener('DOMContentLoaded', () => {
	const rowpopover = document.querySelector('#rowpopover');
	partsPopover = new Popover(rowpopover, {
		container: 'body',
		trigger: 'manual',
		html: true,
		offset: [0, 20],
		animation: false,
		title: () => partsPopoverTitle,
		content: () => partsPopoverContent,
	});

	document.addEventListener('mousemove', ({ pageX: x, pageY: y }) => {
		rowpopover.style.setProperty("left", `${x}px`);
		rowpopover.style.setProperty("top", `${y}px`);
		partsPopover.update();
	});
});
