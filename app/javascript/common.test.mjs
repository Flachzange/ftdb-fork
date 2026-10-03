import { formatHistNumbers, formatProdPeriods } from './common';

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
