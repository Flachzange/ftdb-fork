import { readFileSync } from 'node:fs';
import { parse } from 'vue/compiler-sfc';
import { resolveFieldData } from '@primeuix/utils/object';
import { columnField, formatCsvValue, formatHistNumbers, formatProdPeriods, i18n } from './common';

// Export, global filter and sorting of PrimeVue read "field" ("sort-field" for sorting only).
const tableColumns = () => {
	const source = readFileSync('app/javascript/searchtablecomponent.vue', 'utf8');
	const table = parse(source).descriptor.template.ast.children.find(node => node.tag === 'DataTable');
	return table.children.filter(node => node.tag === 'Column').map(column =>
		Object.fromEntries(column.props.filter(prop => prop.value).map(prop => [prop.name, prop.value.content])));
};
const column = (key) => tableColumns().find(col => (col['column-key'] || col.field) === key);

test('formatHistNumbers', () => {
	expect(formatHistNumbers([])).toBe("");
	expect(formatHistNumbers([{number: "32879", year: 1989}])).toBe("32879 (1989)");
	expect(formatHistNumbers([{number: "49113", year: 2002}, {number: "49112", year: 1999}, {number: "40994", year: 2006}, {year: 2008}])).toBe("49112 (1999-2001),\n49113 (2002-2005),\n40994 (2006-2007)");
	expect(formatHistNumbers([{number: "75302", year: 2007}, {year: 2016}, {number: "215786", year: 2025}])).toBe("75302 (2007-2015),\n215786 (2025)");
	expect(formatHistNumbers([{number: "75302", year: 2007}, {number: "", year: 2016}, {number: "215786", year: 2025}])).toBe("75302 (2007-2015),\n215786 (2025)");
});

test('formatProdPeriods', () => {
	expect(formatProdPeriods([])).toBe("");
	expect(formatProdPeriods([{from: 1960, until: 1989}])).toBe("1960-1989");
	expect(formatProdPeriods([{from: 1960}])).toBe("1960-");
	expect(formatProdPeriods([{from: 1960, until: 1980}, {from: 1990, until: 1999}])).toBe("1960-1980,\n1990-1999");
});

test('tables export, filter and sort by the name of the article', () => {
	const group = {title: "Gruppe 1"};
	const rows = [{base_title: "Eigenname", part_group: group}, {base_title: "Gruppe 1", part_group: group}];
	const {field, 'sort-field': sortField} = column('part_group.title');
	expect(rows.map(row => resolveFieldData(row, field))).toEqual(["Eigenname", "Gruppe 1"]);
	expect(sortField || field).toBe(columnField('part_group.title'));
});

test('tables export, filter and sort by the measures of the article', () => {
	const group = {weight: 10, length: 20, width: 30, height: 40};
	const rows = [{weight: 8, length: 18, width: 28, height: 38, part_group: group}, {weight: 12, length: 22, width: 32, height: 42, part_group: group}];
	const fields = ['weight', 'length', 'width', 'height'].map(name => {
		const {field, 'sort-field': sortField} = column(`part_group.${name}`);
		expect(sortField || field).toBe(columnField(`part_group.${name}`));
		return field;
	});
	expect(rows.map(row => fields.map(field => resolveFieldData(row, field)))).toEqual([[8, 18, 28, 38], [12, 22, 32, 42]]);
});

test('columnField knows the sort field of every column', () => {
	['part_group.title', 'part_group.category.title', 'price', 'year'].forEach(key => {
		const col = column(key) || tableColumns().find(col => col.field === columnField(key));
		expect(col['sort-field'] || col.field).toBe(columnField(key));
	});
});

test('tables export, filter and sort by the name of the category and filter by the amount of the price', () => {
	const row = {price: {foreign_price: 12.5, foreign_currency: "EUR"}, part_group: {category: {id: 7, title: "Bausteine"}}};
	const category = column('part_group.category.id');
	expect(resolveFieldData(row, category.field)).toBe("Bausteine");
	expect(category['sort-field'] || category.field).toBe(columnField('part_group.category.title'));
	expect(columnField('part_group.category.id')).toBe('part_group.category.title'); // saved by older versions
	expect(resolveFieldData(row, column('price')['filter-field'])).toBe(12.5);
});

test('formatCsvValue', () => {
	i18n.locale = 'de';
	const base = "https://example.test";
	expect(formatCsvValue('image', "/rails/active_storage/a.png", base)).toBe("https://example.test/rails/active_storage/a.png");
	expect(formatCsvValue('image', "https://other.test/a.png?b=1", base)).toBe("https://other.test/a.png?b=1");
	expect(formatCsvValue('colors', ["black", "blue"], base)).toBe("schwarz, blau");
	expect(formatCsvValue('hist_numbers', [{number: "32879", year: 1989}, {year: 1999}], base)).toBe("32879 (1989), - (1999)");
	expect(formatCsvValue('prod_periods', [{from: 1960, until: 1980}, {from: 1990}], base)).toBe("1960 - 1980, 1990 - ");
	expect(formatCsvValue('price', {foreign_price: 12.5, foreign_currency: "EUR"}, base)).toBe((12.5).toLocaleString(undefined, {style: "currency", currency: "EUR"}));
	expect(formatCsvValue('price', {foreign_price: null, foreign_currency: null}, base)).toBe("");
	expect(formatCsvValue('bio', false, base)).toBe("Nein");
	expect(formatCsvValue('language', "de", base)).toBe("deutsch");
	expect(formatCsvValue('base_title', 'Platte 15"', base)).toBe('Platte 15""');
});
