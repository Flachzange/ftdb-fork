import Aura from '@primeuix/themes/aura';
import { definePreset } from '@primeuix/themes';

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
