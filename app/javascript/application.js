// Entry point for the build script in your package.json

import Rails from "@rails/ujs"
import * as ActiveStorage from "@rails/activestorage"
import "./channels"

require("@popperjs/core")
import { Popover } from 'bootstrap';

import { I18n } from "i18n-js";
import translations from "./translations.json";

import $ from 'jquery';
import 'select2';

// https://www.npmjs.com/package/i18n-js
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

window.loadParlistPartsSelect = () => {
	const urlParts = new URL(window.location.href);
	urlParts.pathname = "/parts"
	$('.select2-partlist-part').select2({
		ajax: {
			url: urlParts.href,
			dataType: 'json',
			data: (params) => {
				return {
					searchtext: params.term,
					searchcolums: JSON.stringify(["part_group.title", "current_number"])
				};
			},
			cache: true,
			processResults: (data, params) => {
				return {results: data.content};
			},
		},
		minimumInputLength: 2,
		templateResult: (repo) => {
			if (repo.loading) {
				return repo.text;
			}
			var $container = $(
			  "<div class='select2-result-repository clearfix'>" +
			    "<div class='select2-result-repository__image'><img src='" + (repo.image || '') + "' style='max-width: 96px; max-height: 96px;'/></div>" +
			    "<div class='select2-result-repository__meta'>" +
			      "<div class='select2-result-repository__title'></div>" +
			      "<div class='select2-result-repository__description'></div>" +
			      "<div class='select2-result-repository__statistics'>" +
			        "<div class='select2-result-repository__cat'></div>" +
			      "</div>" +
			    "</div>" +
			  "</div>"
			);
			$container.find(".select2-result-repository__title").text(repo.current_number);
			const color = repo.color1 ? i18n.t(repo.color1, {scope: "colors"}) : '';
			$container.find(".select2-result-repository__description").text(repo.part_group.title + ' ' + color);
			$container.find(".select2-result-repository__cat").append(repo.part_group.category.full_title);
			return $container;
		},
		templateSelection: (repo) => {
			if (repo.text) {
				return repo.text;
			}
			const color = repo.color1 ? i18n.t(repo.color1, {scope: "colors"}) : '';
			return repo.part_group.title + " " + color + " (" + repo.current_number + ")";
		},
	});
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

	loadParlistPartsSelect();
	$(".add_part_list_item").on("click", function() {
		loadParlistPartsSelect();
	});
});
import "./controllers"
