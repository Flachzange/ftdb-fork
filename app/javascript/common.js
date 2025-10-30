export const formatHistNumbers = (histnums) => {
	return histnums?.sort((a,b) => a.year-b.year).map((hn, i, hns) => {
		const until = i < hns.length-1 ? hns[i+1].year-1 : undefined;
		const lastIsEmpty = i === hns.length-1 && (!hn.number || hn.number === '-');
		if (lastIsEmpty) return null;
		return `${hn.number || "-"} (${hn.year}${until && until !== hn.year ? ('-' + until) : ''})`;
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
