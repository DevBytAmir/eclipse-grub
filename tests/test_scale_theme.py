import unittest

from tools.scale_theme import scale_theme


class ScaleThemeTests(unittest.TestCase):
    def test_scales_generated_font_names(self):
        theme = (
            'terminal-font: "Space Grotesk Regular 20"\n'
            'selected_item_font = "Space Grotesk Bold 26"\n'
            'font = "Chakra Petch SemiBold Regular 44"\n'
        )
        expected = (
            'terminal-font: "Space Grotesk Regular 15"\n'
            'selected_item_font = "Space Grotesk Bold 20"\n'
            'font = "Chakra Petch SemiBold Regular 33"\n'
        )
        self.assertEqual(scale_theme(theme, 0.75), expected)

    def test_font_sizes_have_a_minimum_of_eight(self):
        self.assertEqual(
            scale_theme('font = "Space Grotesk Regular 20"\n', 0.1),
            'font = "Space Grotesk Regular 8"\n',
        )

    def test_scales_menu_item_sizes_and_preserves_spacing(self):
        theme = "  item_height  =  50\n  item_spacing = 10\n  item_padding=4\n"
        expected = "  item_height  =  38\n  item_spacing = 8\n  item_padding=3\n"
        self.assertEqual(scale_theme(theme, 0.75), expected)

    def test_leaves_unrelated_lines_untouched(self):
        theme = (
            '# item_height = 50\n'
            'font = "Unrelated Font Regular 20"\n'
            'left = 30%\n'
            'icon_height = 40\n'
            'text = "Booting in 10 seconds"\n'
        )
        self.assertEqual(scale_theme(theme, 0.75), theme)
