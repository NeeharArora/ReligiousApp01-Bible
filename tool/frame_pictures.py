"""Turn plain iPhone screenshots into App Store pictures: a headline above the screen.

Usage: frame_pictures.py IN_FOLDER OUT_FOLDER FONT.ttf   (1320 x 2868, the size Apple asks for)
"""
import os, sys
from PIL import Image, ImageDraw, ImageFont

SIZE = (1320, 2868)
# Name in the App Store, screenshot it is made from, headline, ground and ink.
PICTURES = [
    ('01-verse', '1-verse', 'A Bible verse and\nwhat it means', '#4A2C7A', '#FFFFFF'),
    ('02-home-widgets', '2-home-widgets', 'Verses on your\nHome Screen', '#F4D680', '#2B1D04'),
    ('03-lock-widgets', '3-lock-widgets', 'Verses on your\nLock Screen', '#17356E', '#FFFFFF'),
    ('04-interval', '7-interval', 'A new verse as\noften as you like', '#F6DADA', '#3A1418'),
    ('05-books', '10-books', 'Swipe through\nall 66 books', '#235C43', '#FFFFFF'),
    ('06-next-verse', '2-next-verse', 'Over 28,000\nverses explained', '#ECE0CB', '#2E2212'),
    ('07-bible', '3-bible', 'Two complete\nBibles', '#8E1F2F', '#FFFFFF'),
    ('08-topics', '4-topics', 'Ten topics to\nchoose from', '#D3E6F7', '#10263D'),
    ('09-menu', '5-menu', 'Keep the verses\nyou love', '#262833', '#FFFFFF'),
    ('10-wallpapers', '6-wallpapers', 'Wallpapers for\nyour iPhone', '#F4D680', '#2B1D04'),
]
source, out, font_file = sys.argv[1:]
os.makedirs(out, exist_ok=True)
for name, shot_name, headline, ground, ink in PICTURES:
    shot = Image.open(f'{source}/{shot_name}.png').convert('RGB')
    page = Image.new('RGB', SIZE, ground)
    draw = ImageDraw.Draw(page)
    font = ImageFont.truetype(font_file, 122)
    draw.multiline_text((SIZE[0] / 2, 330), headline, font=font, fill=ink, anchor='mm', align='center', spacing=24)
    width = 1060
    height = round(shot.height * width / shot.width)
    x, y = (SIZE[0] - width) // 2, 640
    draw.rounded_rectangle((x - 18, y - 18, x + width + 18, y + height + 18), 158, fill='#111111')
    mask = Image.new('L', (width, height), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, width - 1, height - 1), 140, fill=255)
    page.paste(shot.resize((width, height), Image.LANCZOS), (x, y), mask)
    page.save(f'{out}/{name}.png')
