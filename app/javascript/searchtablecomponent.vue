<script>
// https://primevue.org/datatable/
import DataTable from 'primevue/datatable';
import Column from 'primevue/column';
import IconField from 'primevue/iconfield';
import InputIcon from 'primevue/inputicon';
import InputText from 'primevue/inputtext';
import Button from 'primevue/button';
import Select from 'primevue/select';
import MultiSelect from 'primevue/multiselect';
import { FilterMatchMode } from '@primevue/core/api';
import { marked } from 'marked';
import { formatHistNumbers, formatProdPeriods, getLocalStorage, i18n } from './common';
import Popover from 'bootstrap/js/dist/popover';

const getPartListHiddenColums = () => {
	return {
		...{
			'image': false,
			'part_group.title': false,
			'current_number': true,
			'hist_numbers': false,
			'prod_periods': true,
			'year': true,
			'remarks': true,
			'part_group.remarks': true,
			'remarks': true,
			'part_group.weight': true,
			'colors': false,
			'bio': true,
			'language': true,
			'part_group.length': true,
			'part_group.width': true,
			'part_group.height': true,
			'my_part.count': false,
			'my_part.comment': false,
			'part_group.category.title': true,
			'model_count': true,
			'price': true,
		},
		...JSON.parse(getLocalStorage('parts_hidden_columns', "{}")),
	};
}

{
	try {
		// cleanup old entry names
		const hidden_columns = getPartListHiddenColums();
		delete hidden_columns["articleCounts"];
		delete hidden_columns["mycomment"];
		window.localStorage.setItem('parts_hidden_columns', JSON.stringify(hidden_columns));
	} catch (e) {
		console.error("parts_hidden_columns cleanup failed", e);
	}
}

// https://webaim.org/resources/contrastchecker/
const COLOR_MAP = {
	'pink': {fg: "black"},
	'silver': {fg: "black"},
	'white': {fg: "black"},
	'orange': {fg: "black"},
	'transparent': {fg: "black", bg: "#f0f0f0"},
	'yellow': {fg: "#000"},
	'metallic': {fg: "black", bg: "#b6b6b6"},
	'chrome': {fg: "black", bg: "#d8dbde"},
	'greywhite': {fg: "black", bg: "#efefef"}
};

const fetchCategories = async () => {
	const url = new URL(window.location.href);
	url.pathname = "/categories"
	return fetch(url.href, {headers: {'Accept': 'application/json'}}).then(response => response.json()).then(data => {
		const categories = data.reduce((acc, cur) => {acc[cur.id] = cur; return acc;}, {});
		const all_parents = (cat) => {
			const l = [];
			while(cat) {
				l.push(cat);
				cat = categories[cat.parent_id];
			}
			return l.reverse();
		};
		data.forEach(cur => cur.full_title = all_parents(cur).map(cat => cat.title).join(" / "));
		return categories;
	}).catch(error => {
		console.error(error);
	});
};

class PartsPopover {
	constructor(element) {
		this.partsPopoverShow = false;
		this.partsPopoverContent = undefined;
		this.partsPopoverTitle = undefined;
		this.mouse_x = undefined;
		this.mouse_y = undefined;

		this.partsPopover = new Popover(element, {
			container: 'body',
			trigger: 'manual',
			html: true,
			offset: [0, 30],
			animation: false,
			title: () => this.partsPopoverTitle,
			content: () => this.partsPopoverContent,
			placement: 'bottom',
		});

		document.addEventListener('mousemove', ({ pageX, pageY, clientX, clientY }) => {
			this.mouse_x = pageX;
			this.mouse_y = pageY;
		});
	}

	show(id) {
		this.partsPopoverShow = true;
		const url = new URL(window.location.href);
		url.pathname = `/parts/${id}/overlay`
		this.partsPopoverTitle = null;
		this.partsPopoverContent = null;
		fetch(url.href).then(response => response.text()).then(data => {
			const parser = new DOMParser();
			const overlay = parser.parseFromString(data, "text/html");
			const a = document.querySelector("tr > :hover a");
			const rowpopover = document.querySelector('#rowpopover');
			const body = overlay.querySelector("#body");
			if (this.partsPopoverShow && body && body.textContent?.trim().length > 0 && a) {
				const y = window.pageYOffset + a.getBoundingClientRect().bottom; // position on lower edge of current row
				rowpopover.style.setProperty("left", `${this.mouse_x}px`);
				rowpopover.style.setProperty("top", `${y}px`);
				this.partsPopoverTitle = overlay.querySelector("#title").innerHTML;
				this.partsPopoverContent = overlay.querySelector("#body").innerHTML;
				this.partsPopover.show();
			} else {
				this.hide();
			}
		}).catch(error => {
			console.error("Failed to fetch", error);
			this.hide();
		});
	}

	hide() {
		this.partsPopoverShow = false;
		this.partsPopover.hide();
	}
}


export default {
	components: {
		DataTable, Column, IconField, InputIcon, InputText, Button, Select, MultiSelect
	},
	props: {
		'serverside': {type: Boolean, default: true},
		'category': {type: String, default: undefined},
		'colors': {type: Array, default: []},
		'languages': {type: Array, default: []},
		'urlpath': {type: String, default: "/parts"},
		'hasUser': {type: Boolean, default: false},
		'editCount': {type: Boolean, default: true},
		'hasAmount': {type: Boolean, default: false},
		'stateKey': {type: String, default: "dt-searchtable"},
		'selectable': {type: Boolean, default: false},
		'rowClass': {default: undefined},
		'hasCount': {type: Boolean, default: false},
		'loading': {type: Boolean, default: false},
		'paged': {type: Boolean, default: true},
		'fixedHeader': {type: Boolean, default: true},
		'hasPartNumber': {type: Boolean, default: false},
		'size': {default: undefined},
		'expandable': {type: Boolean, default: false},
		'onLoad': {type: Function, default: undefined},
		'onRowExpand': {type: Function, default: undefined},
	},
	data() {
		const url = new URL(window.location);
		return {
			data: {content: [], totalElements: 0},
			pageOptions: {currentPage: 1, currentPerPage: 20},
			sortOptions: [{"field": "year", "type": "desc"}],
			filters: {
				'global': {value: null, matchMode: FilterMatchMode.CONTAINS},
				'part_group.title': {value: null, matchMode: FilterMatchMode.CONTAINS},
				'current_number': {value: null, matchMode: FilterMatchMode.CONTAINS},
				'remarks': {value: null, matchMode: FilterMatchMode.CONTAINS},
				'part_group.remarks': {value: null, matchMode: FilterMatchMode.CONTAINS},
				'colors': {value: null, matchMode: FilterMatchMode.EQUALS},
				'bio': {value: null, matchMode: FilterMatchMode.EQUALS},
				'language': {value: null, matchMode: FilterMatchMode.EQUALS},
				'my_part.comment': {value: null, matchMode: FilterMatchMode.CONTAINS},
			},
			isLoading: true,
			lastSearchTerm: url.searchParams.get("keyword") || url.searchParams.get("fulltext")?.replace(/["]+/g, '') || "",
			myCommentOptions: [...document.querySelectorAll("#myCommentOptions option")].map(opt => opt.value),
			hidden_columns: getPartListHiddenColums(),
			selected: null,
			expandedRows: [],
		}
	},
	mounted() {
		if (Object.entries(this.hidden_columns).filter(e => e[1]).map(e => e[0]).some(e => this.sortOptions.map(opt => opt.field).includes(e))) {
			// reset to default sort column if field is not in columns
			this.sortOptions = [{field: "year", type: "desc"}];
		}
		this.$refs.dt.d_first = 0;
		this.updateCatLinks();
		this.fetchDataTable();
		this.partsPopover = new PartsPopover(document.querySelector('#rowpopover'));
	},
	updated() {
		$(".myComment").autocomplete({
			source: this.myCommentOptions
		});
		$(".myComment").removeClass("myComment"); // init only once
	},
	watch: {
		lastSearchTerm(oldSearch, newSearch) {
			this.updateCatLinks();
			this.fetchDataTable();
		},
	},
	methods: {
		fetchServerSideData(size, cb) {
			const url = new URL(window.location.href);
			url.pathname = this.urlpath;
			url.searchParams.append('searchtext', this.lastSearchTerm);
			url.searchParams.append('searchcolums', JSON.stringify(Object.entries(this.hidden_columns).filter(entry => !entry[1]).map(entry => entry[0]))); // only visible columns
			url.searchParams.append('page', this.pageOptions.currentPage);
			url.searchParams.append('size', size !== undefined ? size : this.pageOptions.currentPerPage);
			url.searchParams.append('sortBy', this.sortOptions.map(sort => sort.field).join(","));
			url.searchParams.append('sortAsc', this.sortOptions.map(sort => sort.type === "asc").join(","));
			url.searchParams.append('filters', JSON.stringify(this.getFilters()));
			url.searchParams.append('include_my_parts', true);
			if (this.category) {
				url.searchParams.append('category', this.category);
			}
			fetch(url.href, {headers: {'Accept': 'application/json'}}).then(response => response.json()).then(data => {
				cb(data);
			}).catch(error => {
				console.error(error);
				cb(undefined, error);
			});
		},
		fetchDataTable() {
			this.isLoading = true;
			const searchTerm = this.lastSearchTerm;
			(async () => {
				if (!this.categories) {
					this.categories = await fetchCategories();
				}

				if (!this.serverside) {
					const url = new URL(window.location.href);
					url.pathname = this.urlpath;
					fetch(url.href, {headers: {'Accept': 'application/json'}}).then(response => response.json()).then(data => {
						data.forEach(part => part.part_group.category.full_title = this.categories[part.part_group.category.id]?.full_title);
						this.data.content = data;
						this.data.totalElements = data.length;
						this.isLoading = false;
						if (this.onLoad) {
							this.onLoad(this.data);
						}
					});
				} else {
					this.fetchServerSideData(undefined, (data, err) => {
						if (searchTerm === this.lastSearchTerm) {
							this.isLoading = false;
							data?.content?.forEach(part => part.part_group.category.full_title = this.categories[part.part_group.category.id]?.full_title);
							this.data = data;
						}
					});
				}
			})();
		},
		isGrouping() {
			return Object.keys(this.sortOptions).length === 0;
		},
		updateCatLinks() {
			document.querySelectorAll(".catlink").forEach(catlink => {
				const orighref = new URL(catlink.href).origin + catlink.dataset.orighref;
				const url = new URL(orighref);
				if (this.lastSearchTerm) {
					url.searchParams.append("keyword", this.lastSearchTerm);
				}
				catlink.href = url.href;
			});
		},
		onPageChange(params) {
			this.pageOptions.currentPage = params.page+1;
			this.pageOptions.currentPerPage = params.rows;
			this.fetchDataTable();
		},
		getFilters() {
			return Object.entries(this.filters).reduce((acc, entry) => {
				if (entry[1].value) {
					acc[entry[0]] = entry[1].value;
				}
				return acc;
			}, {});
		},
		onFilterChange(params) {
			this.fetchDataTable();
		},
		onSortChange(params, fetchData) {
			this.sortOptions = params.multiSortMeta.map(sort => ({field: sort.field, type: sort.order === 1 ? 'asc' : sort.order === -1 ? 'desc' : undefined}));
			if (fetchData) {
				this.fetchDataTable();
			}
		},
		toggleColumn(event) {
			const visible = event.value;
			Object.keys(this.hidden_columns).forEach(col => {
				this.hidden_columns[col] = !visible.includes(col);
			});
			if (this.serverside) {
				this.fetchDataTable(); // we search on all visible fields, so update results if visible fields change
			}
			window.localStorage.setItem('parts_hidden_columns', JSON.stringify(this.hidden_columns));
		},
		showPartsPopover(id) {
			this.partsPopover.show(id);
		},
		hidePartsPopover() {
			this.partsPopover.hide();
		},
		t(scope, options) {
			return i18n.t(scope, options);
		},
		getColorBg(color) {
			return COLOR_MAP[color]?.bg || color;
		},
		getColorFg(color) {
			return COLOR_MAP[color]?.fg || "#fff";
		},
		articleCountsChanged(event) {
			fetch('/my_parts', {method: 'POST', headers: {'X-CSRF-Token': document.querySelector('meta[name="csrf-token"]').content, 'Accept': 'application/json', 'Content-Type': 'application/json'}, body: JSON.stringify({my_part: {part_id: event.target.dataset.id, count: event.target.value}})}).then(response => { if (!response.ok) throw new Error("Save failed"); }).catch(error => {
				alert("Failed to save!");
			});
		},
		mycommentChanged(event) {
			const comment = event.target.value;
			if (comment && !this.myCommentOptions.includes(comment)) {
				this.myCommentOptions.push(comment);
			}
			fetch('/my_parts', {method: 'POST', headers: {'X-CSRF-Token': document.querySelector('meta[name="csrf-token"]').content, 'Accept': 'application/json', 'Content-Type': 'application/json'}, body: JSON.stringify({my_part: {part_id: event.target.dataset.id, comment: comment}})}).then(response => { if (!response.ok) throw new Error("Save failed"); }).catch(error => {
				alert("Failed to save!");
			});
		},
		formatMarkdown(s) {
			return s ? marked.parse(s) : s;
		},
		exportCsv() {
			if (!this.serverside) {
				this.$refs.dt.exportCSV();
			} else {
				this.isLoading = true;
				this.fetchServerSideData(-1, (res, err) => {
					this.isLoading = false;
					this.$refs.dt.exportCSV({}, res.content);
				});
			}
		},
		csvExportFormat({data, field}) {
			switch (field) {
				case 'hist_numbers':
					return data.map(el => `${el.number || "-"} (${el.year})`).join(", ");
				case 'prod_periods':
					return data.map(el => `${el.from} - ${el.until || ""}`).join(", ");
				case 'image':
					const url = new URL(window.location.href);
					url.pathname = data;
					return url.href;
				default:
					return String(data).replace(/"/g, '""')
			}
		},
		onStateRestore(params) {
			this.pageOptions.currentPerPage = params.rows;
			this.onSortChange(params, false);
			// reset filters on start
			Object.keys(this.filters).forEach(key => {
				this.filters[key].value = null;
			});
		},
		formatHistNumbers(histnums) {
			return formatHistNumbers(histnums);
		},
		formatProdPeriods(periods) {
			return formatProdPeriods(periods);
		},
	},
}
</script>

<template>
	<DataTable ref="dt" :value="data?.content" striped-rows removable-sort :multi-sort-meta="sortOptions.map(opt => ({field: opt.field, order: (opt.type == 'asc' ? 1 : -1)}))" :scrollable="fixedHeader" scroll-height="flex" :state-key="stateKey" state-storage="local" :reorderable-columns="true" :paginator="paged" :rows="pageOptions.currentPerPage" :rows-per-page-options="[10, 20, 50, 100]" :loading="isLoading || loading" :total-records="data?.totalElements" :row-group-mode="isGrouping() ? 'subheader' : undefined" :group-rows-by="isGrouping() ? 'part_group.category.full_title' : undefined" @sort="onSortChange($event, serverside ? true : false)"
		:lazy="serverside"
		@page="serverside && onPageChange($event)"
		paginator-template="RowsPerPageDropdown FirstPageLink PrevPageLink CurrentPageReport NextPageLink LastPageLink"
		:current-page-report-template="t('pagination')"
		filter-display="menu" v-model:filters="filters"
		@filter="serverside && onFilterChange($event)"
		resizable-columns
		sort-mode="multiple"
		csv-separator=";" :export-function="csvExportFormat"
		v-model:selection="selected"
		:row-class="rowClass"
		@state-restore="onStateRestore($event)"
		:size="size"
		v-model:expanded-rows="expandedRows" @rowExpand="onRowExpand"
		>
		<template #header>
			<div class="row">
				<div class="col-lg-10 col-9">
					<IconField>
						<InputIcon class="bi bi-search"></InputIcon>
						<InputText v-if="serverside" v-model="lastSearchTerm" :placeholder="t('part.search.description')" title="&quot;Baustein 30&quot; -Bohrung schwarz" fluid autofocus></InputText>
						<InputText v-if="!serverside" v-model="filters['global'].value" :placeholder="t('part.search.description')" title="&quot;Baustein 30&quot; -Bohrung schwarz" fluid autofocus></InputText>
					</IconField>
				</div>
				<div class="col-lg-2 col-3 text-end">
					<div class="btn-group" role="group">
						<slot name="headerbutton"></slot>
						<Button icon="bi bi-download" :title="t('csvExport')" @click="this.exportCsv()" class="btn"></Button>
						<MultiSelect :options="Object.entries(hidden_columns).filter(entry => !['image', 'part_group.title'].includes(entry[0])).map(entry => ({value: entry[0], text: t((entry[0].startsWith('part_group') ? '' : 'part.') + entry[0], { count: 2, defaultValue: t(entry[0].replace('part_group', 'part')) })})).sort((a,b) => a.text.localeCompare(b.text))" option-label="text" option-value="value" :show-toggle-all="false" :placeholder="t('columnsDisplay')" class="btn"
							:default-value="Object.entries(hidden_columns).filter(entry => !entry[1]).map(entry => entry[0])"
							:title="t('columnsDisplay')" @change="toggleColumn($event)">
							<template #value>
								<i class="bi bi-sliders2"></i>
							</template>
						</MultiSelect>
					</div>
				</div>
			</div>
		</template>
		<template #groupheader="props">
			<a :href='(props.data.part_group.category.sfpartsid ? "/categories.php?id=" + props.data.part_group.category.sfpartsid : "/categories/" + props.data.part_group.category.id + "?") + "&keyword=" + this.lastSearchTerm' class="link-dark">
				{{ props.data.part_group.category.full_title }}
			</a>
		</template>
		<Column v-if="expandable" expander header-style="width: 5rem"></Column>
		<Column field="check" v-if="selectable" selectionMode="multiple" header-style="width: 3rem"></Column>
		<Column sortable v-if="hasAmount" field="amount" :header="t('part_list_entry.amount')" style="min-width: 10vw;">
			<template #body="props">
				{{props.data.amount?.toLocaleString()}}
			</template>
		</Column>
		<Column v-if="!hidden_columns['image']" field="image" :header="t('part.image')" style="min-width: 10vw;">
			<template #body="props">
				<a :href='props.data.ftdb30TicketNumber ? "/ft-article/" + props.data.ftdb30TicketNumber : "/parts/" + props.data.id'>
					<img :src="props.data.image" v-if="props.data.image && !isLoading" style="max-width: 100%; max-height: 96px;" :alt="`image of ${props.data.base_title ?? props.data.part_group.title}`"/>
				</a>
			</template>
		</Column>
		<Column sortable v-if="!hidden_columns['part_group.title']" field="part_group.title" sort-field="base_title" :show-filter-match-modes="false" :header="t('part.title')" style="min-width: 10vw;">
			<template #body="props">
				<a :href='props.data.ftdb30TicketNumber ? "/ft-article/" + props.data.ftdb30TicketNumber : "/parts/" + props.data.id' @mouseover='showPartsPopover(props.data.id)' @mouseleave='hidePartsPopover()' :title="t('titlehelp')">
					{{props.data.base_title ?? props.data.part_group.title}}
				</a>
			</template>
			<template #filter="{ filterModel }">
			    <InputText v-model="filterModel.value" type="text" :placeholder="t('filter') + ' ' + t('part.title')"></InputText>
			</template>
		</Column>
		<Column sortable v-if="!hidden_columns['current_number'] && !hasPartNumber" :show-filter-match-modes="false" field="current_number" :header="t('part.current_number')" style="min-width: 10vw;">
			<template #filter="{ filterModel }">
			    <InputText v-model="filterModel.value" type="text" :placeholder="t('filter') + ' ' + t('part.current_number')"></InputText>
			</template>
		</Column>
		<Column sortable v-if="hasPartNumber" :show-filter-match-modes="false" field="part_number" :header="t('part.hist_numbers.one')" style="min-width: 10vw;">
			<template #filter="{ filterModel }">
			    <InputText v-model="filterModel.value" type="text" :placeholder="t('filter') + ' ' + t('part.hist_numbers.one')"></InputText>
			</template>
		</Column>
		<Column v-if="!hidden_columns['hist_numbers']" field="hist_numbers" :header="t('part.hist_numbers', {count: 2})" style="min-width: 10vw;">
			<template #body="props">
				{{ formatHistNumbers(props.data.hist_numbers) }}
			</template>
		</Column>
		<Column v-if="!hidden_columns['prod_periods']" field="prod_periods" :header="t('part.prod_periods', {count: 2})" style="min-width: 10vw;">
			<template #body="props">
				{{ formatProdPeriods(props.data.prod_periods) }}
			</template>
		</Column>
		<Column sortable v-if="!hidden_columns['year']" field="year" :header="t('part.year')" style="min-width: 10vw;"></Column>
		<Column sortable v-if="!hidden_columns['remarks']" field="remarks" :show-filter-match-modes="false" :header="t('part.remarks')" style="min-width: 10vw;">
			<template #body="props">
				<span v-html="formatMarkdown(props.data.remarks)" class="text-wrap"/>
			</template>
			<template #filter="{ filterModel }">
			    <InputText v-model="filterModel.value" type="text" :placeholder="t('filter') + ' ' + t('part.remarks')"></InputText>
			</template>
		</Column>
		<Column sortable v-if="!hidden_columns['part_group.remarks']" field="part_group.remarks" :show-filter-match-modes="false" :header="t('part_group.remarks')" style="min-width: 10vw;">
			<template #body="props">
				<span v-html="formatMarkdown(props.data.part_group.remarks)" class="text-wrap"/>
			</template>
			<template #filter="{ filterModel }">
			    <InputText v-model="filterModel.value" type="text" :placeholder="t('filter') + ' ' + t('part_group.remarks')"></InputText>
			</template>
		</Column>
		<Column sortable v-if="!hidden_columns['part_group.weight']" field="part_group.weight" sort-field="weight" :header="t('part.weight')" style="min-width: 10vw;">
			<template #body="props">
				{{props.data.weight?.toLocaleString()}}
			</template>
		</Column>
		<Column v-if="!hidden_columns['colors']" field="colors" :show-filter-match-modes="false" :header="t('part.colors')" style="min-width: 10vw;">
			<template #body="props">
				<div v-for="color in props.data.colors">
					<span class="badge rounded-pill" :style='"background-color: " + getColorBg(color) + " !important; color: " + getColorFg(color) + " !important;"'>
						{{t(color, {scope: "colors"})}}
					</span>
				</div>
			</template>
			<template #filter="{ filterModel }">
				<Select v-model="filterModel.value" :options='colors.map(color => ({value: color, text: t(color, {scope: "colors"})})).sort((a, b) => {return a.text.localeCompare(b.text)})' option-label="text" option-value="value" :placeholder="t('filter') + ' ' + t('part.colors')" show-clear></Select>
			</template>
		</Column>
		<Column sortable v-if="!hidden_columns['bio']" field="bio" :show-filter-match-modes="false" :header="t('part.bio')" style="min-width: 10vw;">
			<template #body="props">
				{{ props.data.bio != null ? t(props.data.bio.toString(), {scope: "bio"}) : null }}
			</template>
			<template #filter="{ filterModel }">
				<Select v-model="filterModel.value" :options='[{value: "true", text: t("true", {scope: "bio"})}, {value: "false", text: t("false", {scope: "bio"})}]' option-label="text" option-value="value" :placeholder="t('filter') + ' ' + t('part.bio')" show-clear></Select>
			</template>
		</Column>
		<Column sortable v-if="!hidden_columns['language']" field="language" :show-filter-match-modes="false" :header="t('part.language')" style="min-width: 10vw;">
			<template #body="props">
				{{ props.data.language != null ? t(props.data.language, {scope: "languages"}) : null }}
			</template>
			<template #filter="{ filterModel }">
				<Select v-model="filterModel.value" :options='languages.map(lang => ({value: lang, text: t(lang, {scope: "languages"})})).sort((a, b) => {return a.text.localeCompare(b.text)})' option-label="text" option-value="value" :placeholder="t('filter') + ' ' + t('part.language')" show-clear></Select>
			</template>
		</Column>
		<Column sortable v-if="!hidden_columns['part_group.length']" field="part_group.length" sort-field="length" :header="t('part.length')" style="min-width: 10vw;">
			<template #body="props">
				{{props.data.length?.toLocaleString()}}
			</template>
		</Column>
		<Column sortable v-if="!hidden_columns['part_group.width']" field="part_group.width" sort-field="width" :header="t('part.width')" style="min-width: 10vw;">
			<template #body="props">
				{{props.data.width?.toLocaleString()}}
			</template>
		</Column>
		<Column sortable v-if="!hidden_columns['part_group.height']" field="part_group.height" sort-field="height" :header="t('part.height')" style="min-width: 10vw;">
			<template #body="props">
				{{props.data.height?.toLocaleString()}}
			</template>
		</Column>
		<Column v-if="(hasCount || hasUser) && !hidden_columns['my_part.count']" field="my_part.count" :header="t('my_part.count')"  style="min-width: 10vw;">
			<template #body="props">
				<input type="number" v-if="editCount" v-bind:data-id="props.data.id" v-model="props.data.my_part.count" @input="articleCountsChanged" min="-9999" max="9999" :title="t('part.articleCountsDesc')">
				<span v-if="!editCount">
					{{props.data.my_part.count?.toLocaleString()}}
				</span>
			</template>
		</Column>
		<Column v-if="hasUser && !hidden_columns['my_part.comment']" field="my_part.comment" :header="t('my_part.comment')" style="min-width: 10vw;">
			<template #body="props">
				<textarea class="myComment" v-bind:data-id="props.data.id" v-model="props.data.my_part.comment" @blur="mycommentChanged" style="width:100%;" :title="t('part.myCommentDesc')">
				</textarea>
			</template>
		</Column>
		<Column sortable v-if="!hidden_columns['part_group.category.title']" field="part_group.category.id" :header="t('part.category.title')" style="min-width: 10vw;">
			<template #body="props">
				<a :href='"/categories/" + props.data.part_group.category.id'>
					{{props.data.part_group.category.title}}
				</a>
			</template>
		</Column>
		<Column sortable v-if="!hidden_columns['model_count']" field="model_count" :header="t('part.model_count')" style="min-width: 10vw;">
			<template #body="props">
				{{props.data.model_count?.toLocaleString()}}
			</template>
		</Column>
		<Column sortable v-if="!hidden_columns['price']" field="price" sort-field="price.base_price" :header="t('part.price')" style="min-width: 10vw;">
			<template #body="props">
				{{props.data.price.foreign_price?.toLocaleString(undefined, {style: "currency", currency: props.data.price.foreign_currency})}}
			</template>
		</Column>
		<template #expansion="props">
			<div class="p-4">
				<slot name="expansion" :data="props.data"></slot>
			</div>
		</template>
		 <template #footer>
			<slot name="footer"></slot>
		 </template>
	</DataTable>
</template>
