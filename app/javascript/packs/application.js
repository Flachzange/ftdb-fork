// This file is automatically compiled by Webpack, along with any other files
// present in this directory. You're encouraged to place your actual application logic in
// a relevant structure within app/javascript and only use these pack files to reference
// that code so it'll be compiled.

import Rails from "@rails/ujs"
import * as ActiveStorage from "@rails/activestorage"
import "channels"

require("@popperjs/core")
import { Popover } from 'bootstrap';
import 'bootstrap-icons/font/bootstrap-icons.css'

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
	fetch(url.href).then(response => response.text()).then(data => {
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
		trigger: '',
		html: true,
		offset: [0, 20],
		title: () => partsPopoverTitle,
		content: () => partsPopoverContent,
	});

	document.addEventListener('mousemove', ({ clientX: x, clientY: y }) => {
		rowpopover.style.setProperty("left", `${x}px`);
		rowpopover.style.setProperty("top", `${y}px`);
		partsPopover.update();
	});
});
