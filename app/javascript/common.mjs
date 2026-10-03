import { I18n } from "i18n-js";
import translations from "./translations.json";

import Aura from '@primeuix/themes/aura';
import { definePreset } from '@primeuix/themes';

// https://www.npmjs.com/package/i18n-js
export const i18n = new I18n(translations);
if (typeof document !== 'undefined') {
	i18n.locale = document.documentElement.lang;
}
i18n.missingBehavior = "guess";

export const formatHistNumbers = (histnums) => {
	return histnums?.sort((a,b) => a.year-b.year).map((hn, i, hns) => {
		const until = i < hns.length-1 ? hns[i+1].year-1 : undefined;
		if (!hn.number) return null;
		return `${hn.number || "-"} (${hn.year}${until && until !== hn.year ? ('-' + until) : ''})`;
	}).filter(hn => hn != null).join(",\n");
};

export const formatProdPeriods = (periods) => {
	return periods?.sort((a,b) => a.from-b.from).map((period) => {
		return `${period.from}-${period.until || ''}`;
	}).filter(hn => hn != null).join(",\n");
};

export const getLocalStorage = (key, defaultValue) => {
	try {
		return window.localStorage.getItem(key) || defaultValue;
	} catch(err) {
		console.error(err);
	}
	return defaultValue;
}

export const Presetftdb = definePreset(Aura, {
	semantic: {
		colorScheme: {
			light: {
				primary: {
					color: '#0071bc',
					//inverseColor: '#ed1c24',
					hoverColor: '{blue.500}',
					activeColor: '#0000ff'
				},
				highlight: {
					background: '{blue.50}',
					//focusBackground: '#0000ff',
					color: '{blue.950}',
					//focusColor: '#ffffff'
				}
			}
		}
	}
});
