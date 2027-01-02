import {formatHistNumbers, i18n} from './common';

const partlistPartsTemplate = (repo) => {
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
	$container.find(".select2-result-repository__title").text(formatHistNumbers(repo.hist_numbers));
	const color = repo.color1 ? i18n.t(repo.color1, {scope: "colors"}) : '';
	$container.find(".select2-result-repository__description").text((repo.base_title ?? repo.part_group.title) + ' ' + color);
	$container.find(".select2-result-repository__cat").append(repo.part_group.category.title);
	$container.find(".select2-result-repository__statistics").append(repo.remarks);
	return $container;
};

const loadParlistPartsSelect = () => {
	const urlParts = new URL(window.location.href);
	urlParts.pathname = "/parts"
	$('.select2-partlist-part').each((idx, element) => {
		if ($(element).hasClass("select2-hidden-accessible")) {
			return; // already initialized
		}
		const categories = element.closest(".supplements")?.dataset.categories;
		if (categories) {
			element.dataset.category = categories;
		}
		$(element).select2({
			ajax: {
				url: urlParts.href,
				dataType: 'json',
				data: (params) => {
					return {
						searchtext: params.term,
						searchcolums: JSON.stringify(["part_group.title", "hist_numbers"]),
						...(element.dataset.category ? {category: element.dataset.category} : {}),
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
				return partlistPartsTemplate(repo);
			},
			templateSelection: (repo) => {
				try {
					repo = JSON.parse(repo.text);
				} catch (e) {}
				if (repo.part_group) {
					return partlistPartsTemplate(repo);
				}
				return repo.text;
			},
		});
		if (element.classList.contains("supplement-item")) {
			if (categories) {
				offerAllCategories(element, categories);
			}
			offerNewSupplement(element);
		}
	});
};

// Posters and other enclosures may be filed outside the instruction categories.
const offerAllCategories = (element, categories) => {
	const texts = element.closest(".supplements").dataset;
	const $dropdown = $(element).data("select2").$dropdown;
	const button = document.createElement("button");
	button.type = "button";
	button.className = "btn btn-link d-block supplement-scope";
	button.textContent = texts.searchAll;
	button.addEventListener("click", () => {
		const filtered = !element.dataset.category;
		element.dataset.category = filtered ? categories : "";
		button.textContent = filtered ? texts.searchAll : texts.searchInstructions;
		$dropdown.find(".select2-search__field").trigger("focus").trigger("input");
	});
	$dropdown.find(".select2-dropdown").append(button);
};

// The dialog lives outside the article form and fills the row it was opened from.
let supplementSelect;

const offerNewSupplement = (element) => {
	const opener = document.getElementById("supplementDialogOpen");
	const button = document.createElement("button");
	button.type = "button";
	button.className = "btn btn-link supplement-create";
	button.textContent = opener.textContent;
	button.addEventListener("mousedown", event => event.stopPropagation());
	button.addEventListener("click", () => {
		const term = $(element).data("select2").$dropdown.find(".select2-search__field").val();
		supplementSelect = element;
		$(element).select2("close");
		const form = document.getElementById("supplementForm");
		form.reset();
		form.querySelector(".errors").textContent = "";
		form.querySelector("[name='part[part_group_attributes][title]']").value = term || "";
		opener.click();
	});
	$(element).data("select2").$dropdown.find(".select2-dropdown").append(button);
};

const createSupplement = (form) => {
	const data = new FormData(form);
	const blank = (name) => !data.get(name);
	if (blank("part[hist_numbers_attributes][0][number]") && blank("part[hist_numbers_attributes][0][year]")) {
		data.delete("part[hist_numbers_attributes][0][number]");
		data.delete("part[hist_numbers_attributes][0][year]");
	}
	const file = data.get("part[attachments_attributes][0][file]");
	if (file?.size > 0) {
		data.set("part[attachments_attributes][0][title]", data.get("part[part_group_attributes][title]"));
	} else {
		data.delete("part[attachments_attributes][0][file]");
	}
	const submit = form.querySelector("[type=submit]");
	const errors = form.querySelector(".errors");
	errors.textContent = "";
	submit.disabled = true;
	return fetch(form.action, {
		method: "POST",
		body: data,
		headers: {
			"Accept": "application/json",
			"X-CSRF-Token": document.querySelector("meta[name=csrf-token]")?.content || "",
		},
	}).then(async response => {
		const result = await response.json();
		if (!response.ok) {
			errors.textContent = (result.errors || [form.dataset.error]).join(", ");
			return;
		}
		$(supplementSelect).empty().append(new Option(JSON.stringify(result), result.id, true, true)).trigger("change");
		form.querySelector("[data-bs-dismiss=modal]").click();
	}).catch(() => {
		errors.textContent = form.dataset.error;
	}).finally(() => {
		submit.disabled = false;
	});
};

// A field of the article repeats the value of its group until it is marked as
// different. Going back and forth keeps what was typed.
const connectOwnValue = (cell) => {
	const toggle = cell.querySelector("input[type=checkbox]");
	const button = cell.querySelector(`label[for="${toggle.id}"]`);
	const fields = [...cell.querySelectorAll("[data-shared]")].map(own => ({own, shared: toggle.form.querySelector(`[name="${own.dataset.shared}"]`), typed: null}));
	const copy = () => {
		if (!toggle.checked) {
			fields.forEach(({own, shared}) => own.value = shared.value);
		}
	};
	fields.forEach(({shared}) => shared.addEventListener("input", copy));
	toggle.addEventListener("change", () => {
		fields.forEach(field => {
			if (toggle.checked) {
				field.own.value = field.typed ?? ("keep" in field.own.dataset ? field.own.value : "");
			} else {
				field.typed = field.own.value;
			}
			field.own.disabled = !toggle.checked;
		});
		copy();
		cell.querySelectorAll("[data-when]").forEach(el => el.hidden = (el.dataset.when === "own") !== toggle.checked);
		button.classList.toggle("btn-primary", toggle.checked);
		button.classList.toggle("btn-outline-secondary", !toggle.checked);
		if (toggle.checked) {
			fields[0].own.focus();
		}
	});
	copy();
};

document.addEventListener('DOMContentLoaded', () => {
	document.querySelectorAll("[data-own-value]").forEach(connectOwnValue);
	loadParlistPartsSelect();
	document.getElementById("supplementForm")?.addEventListener("submit", event => {
		event.preventDefault();
		createSupplement(event.target);
	});
	$(".part_list .add_fields, .supplements .add_fields").on("click", function() {
		loadParlistPartsSelect();
	});
	document.querySelectorAll('.select2-partlist-part').forEach(el => {
		const id = el.options[el.options.selectedIndex]?.value;

		if (id) {
			const url = new URL(window.location.href);
			url.pathname = `/parts/${id}`
			fetch(url.href, {headers: {'Accept': 'application/json'}}).then(response => response.json()).then(data => {
				const select2 = $(el);
				// Workaround: pass the data as json in the text attribute to be able to render the template with it
				const option = new Option(JSON.stringify(data), id, true, true);
				select2.empty().append(option).trigger('change');
			});
		}
	});

	const titleEl = document.getElementsByName("part[part_group_attributes][title]")[0];
	const gidEl = document.getElementsByName("part[part_group_attributes][id]")[0]?.value;
	if (titleEl) {
		titleEl.onblur = (event) => {
			document.querySelector(".titleExistingCheck")?.remove()
			const url = new URL(window.location.href);
			url.pathname = '/parts'
			url.searchParams.set("filters", JSON.stringify({"part_group.title": event.target.value}));
			fetch(url.href, {headers: {'Accept': 'application/json'}}).then(response => response.json()).then(data => {
				if (data.content.filter(part => part.part_group.title === event.target.value && part.part_group.id != gidEl).length > 0) {
					const divNode = document.createElement("div");
					divNode.classList.add("titleExistingCheck");
					divNode.classList.add("text-warning");
					divNode.textContent = i18n.t('existsGroupTitle', {title: event.target.value});
					titleEl.parentElement.appendChild(divNode);
				}
			});
		};
	}
});

