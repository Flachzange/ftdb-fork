// This file is automatically compiled by Webpack, along with any other files
// present in this directory. You're encouraged to place your actual application logic in
// a relevant structure within app/javascript and only use these pack files to reference
// that code so it'll be compiled.

import Rails from "@rails/ujs"
import Turbolinks from "turbolinks"
import * as ActiveStorage from "@rails/activestorage"
import "channels"

require("@popperjs/core")
import "bootstrap"
import 'bootstrap-icons/font/bootstrap-icons.css'
import { createPopper } from '@popperjs/core';

Rails.start()
Turbolinks.start()
ActiveStorage.start()

// Popper Popup
function generateGetBoundingClientRect(x = 0, y = 0) {
	return () => ({
		width: 0,
		height: 0,
		top: y,
		right: x,
		bottom: y,
		left: x,
	});
}

document.addEventListener('DOMContentLoaded', () => {
	const virtualElement = {
		getBoundingClientRect: generateGetBoundingClientRect(),
	};
	const tooltip = document.querySelector('#tooltip');
	const popperInstance = createPopper(virtualElement, tooltip, {
		modifiers: [
			{
				name: 'offset',
				options: {
					offset: [10, 20],
				},
			},
		],
	});

	document.addEventListener('mousemove', ({ clientX: x, clientY: y }) => {
		virtualElement.getBoundingClientRect = generateGetBoundingClientRect(x, y);
		popperInstance.update();
	});
})
