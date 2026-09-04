#!/usr/bin/env python3
"""Convert Artist Data Excel → single talents JSON (final API / _talentData shape)."""

from __future__ import annotations

import json
import re
import zipfile
import xml.etree.ElementTree as ET
from datetime import datetime, timedelta
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
XLSX = Path('/Users/ecbeeinnovations/Downloads/Artist Data-1.xlsx')
OUT_DIR = ROOT / 'assets' / 'data'
TALENTS_OUT = OUT_DIR / 'talents.json'

NS = {'m': 'http://schemas.openxmlformats.org/spreadsheetml/2006/main'}

CITY_STATE = {
    'Chennai': 'Tamil Nadu',
    'Coimbatore': 'Tamil Nadu',
    'Madurai': 'Tamil Nadu',
    'Mumbai': 'Maharashtra',
    'Delhi': 'Delhi',
    'Bengaluru': 'Karnataka',
    'Hyderabad': 'Telangana',
}

DEFAULTS = {
    'email': '',
    'phone_number': '',
    'status': 'approved',
    'organization_id': 0,
    'is_active': True,
    'age': 0,
    'assets': [],
    'available_events': [],
    'business_contacts': {
        'name': '',
        'phone_number': '',
        'email_id': '',
    },
    'govt_id_front_url': '',
    'govt_id_back_url': '',
    'govt_id_type': '',
    'modified_by': 0,
    'product_type': ' ',
    'profile_image': '',
    'pr_manage_events': False,
}


def col_index(cell_ref: str) -> int:
    match = re.match(r'([A-Z]+)', cell_ref)
    if not match:
        return 0
    letters = match.group(1)
    index = 0
    for ch in letters:
        index = index * 26 + (ord(ch) - 64)
    return index - 1


def read_xlsx_rows(path: Path) -> list[list[str]]:
    with zipfile.ZipFile(path) as z:
        shared: list[str] = []
        if 'xl/sharedStrings.xml' in z.namelist():
            root = ET.fromstring(z.read('xl/sharedStrings.xml'))
            for si in root.findall('m:si', NS):
                texts = [t.text or '' for t in si.findall('.//m:t', NS)]
                shared.append(''.join(texts))

        sheet = ET.fromstring(z.read('xl/worksheets/sheet1.xml'))
        parsed_rows: list[tuple[int, list[str]]] = []

        for row in sheet.findall('m:sheetData/m:row', NS):
            row_num = int(row.get('r', '0') or 0)
            cells: dict[int, str] = {}
            max_col = -1
            for cell in row.findall('m:c', NS):
                ref = cell.get('r', '')
                idx = col_index(ref)
                max_col = max(max_col, idx)
                cell_type = cell.get('t')
                value_el = cell.find('m:v', NS)
                if value_el is None:
                    value = ''
                elif cell_type == 's':
                    value = shared[int(value_el.text)]
                else:
                    value = value_el.text or ''
                cells[idx] = value

            if max_col < 0:
                parsed_rows.append((row_num, []))
                continue

            row_values = [cells.get(i, '') for i in range(max_col + 1)]
            parsed_rows.append((row_num, row_values))

        parsed_rows.sort(key=lambda item: item[0])
        return [values for _, values in parsed_rows]


def parse_yes_no(raw: str) -> bool:
    v = (raw or '').strip().lower()
    return v in {'yes', 'y', 'true', '1'}


def parse_delimited(raw: str) -> list[str]:
    text = (raw or '').strip()
    if not text:
        return []
    parts: list[str] = []
    for chunk in text.replace('\n', ',').split(','):
        for piece in chunk.split('&'):
            piece = piece.strip()
            if piece:
                parts.append(piece)
    return parts


def parse_multiline(raw: str) -> list[str]:
    text = (raw or '').strip()
    if not text:
        return []
    items: list[str] = []
    for line in text.split('\n'):
        for piece in line.split(','):
            piece = piece.strip()
            if piece:
                items.append(piece)
    return items


def parse_awards(raw: str) -> list[str]:
    return [
        item
        for item in parse_delimited(raw)
        if item.strip().lower() not in {'nil', 'na', 'n/a', '-'}
    ]


def excel_date_to_iso(raw: str) -> str:
    text = (raw or '').strip()
    if not text:
        return ''
    try:
        serial = float(text)
    except ValueError:
        return text
    dt = datetime(1899, 12, 30) + timedelta(days=int(round(serial)))
    return dt.strftime('%Y-%m-%d')


def normalize_number(raw: str) -> str:
    text = (raw or '').strip()
    if not text:
        return ''
    try:
        value = float(text)
        if value == int(value):
            return str(int(value))
    except ValueError:
        pass
    return text.replace('.0', '') if text.endswith('.0') else text


def make_sku(name: str) -> str:
    return name.strip()


def build_categories(category_names: list[str]) -> list[dict]:
    return [
        {'id': 0, 'categories': name, 'path': f'/{name}'}
        for name in category_names
    ]


def build_name_list(values: list[str]) -> list[dict]:
    return [{'name': value} for value in values]


def build_search(name: str, sku: str, category_names: list[str]) -> list[dict]:
    search: list[dict] = [
        {'name': sku, 'type': 'SKU'},
        {'name': name, 'type': 'Product Name'},
    ]
    for cat in category_names:
        search.append({'name': cat, 'type': 'Category', 'name1': cat})
    return search


def build_availabilities(row: dict[str, str]) -> dict[str, bool]:
    return {
        'photoshoots': parse_yes_no(row.get('Photo Shoots', '')),
        'ramp_show': parse_yes_no(row.get('Ramp Shows', '')),
        'tv_commercials': parse_yes_no(row.get('TV Commercials', '')),
        'music_videos': parse_yes_no(row.get('Music Videos', '')),
        'feature_films': parse_yes_no(row.get('Feature Films', '')),
        'tv_shows': parse_yes_no(row.get('TV Shows', '')),
        'web_series': parse_yes_no(row.get('Web-Series', '')),
        'outstation': parse_yes_no(row.get('Outstation Shoots', '')),
        'international': parse_yes_no(row.get('International Shoots', '')),
        'stay_food_travel': parse_yes_no(row.get('Stay, Food & Travel', '')),
    }


def row_to_talent_data(headers: list[str], values: list[str]) -> dict | None:
    row = {
        headers[i]: values[i] if i < len(values) else ''
        for i in range(len(headers))
    }

    name = row.get('Artist Name', '').strip()
    if not name:
        return None

    category = parse_delimited(row.get('Category', ''))
    city = row.get('City', '').strip()
    sku = make_sku(name)

    talent = {
        # Core API fields (_talentData shape)
        'name': name,
        'email': DEFAULTS['email'],
        'phone_number': DEFAULTS['phone_number'],
        'status': DEFAULTS['status'],
        'organization_id': DEFAULTS['organization_id'],
        'is_active': DEFAULTS['is_active'],
        'about': row.get('Bio', '').strip(),
        'age': DEFAULTS['age'],
        'assets': list(DEFAULTS['assets']),
        'available_events': list(DEFAULTS['available_events']),
        'business_contacts': dict(DEFAULTS['business_contacts']),
        'categories': build_categories(category),
        'govt_id_front_url': DEFAULTS['govt_id_front_url'],
        'govt_id_type': DEFAULTS['govt_id_type'],
        'industry_experiences': normalize_number(row.get('Years of Experience', '')),
        'modified_by': DEFAULTS['modified_by'],
        'product_type': DEFAULTS['product_type'],
        'profile_image': DEFAULTS['profile_image'],
        'sku': sku,
        'pr_manage_events': DEFAULTS['pr_manage_events'],
        'categorynames': build_name_list(category),
        'parentcategories': build_name_list(category),
        'search': build_search(name, sku, category),
        'weight_range': row.get('Weight', '').strip(),
        'govt_id_back_url': DEFAULTS['govt_id_back_url'],
        'gender': row.get('Gender', '').strip(),
        'industry': row.get('Industry', '').strip(),
        'date_of_birth': excel_date_to_iso(row.get('Date of Birth', '')),
        'category': category,
        'notable_works': parse_multiline(row.get('Notable Works', '')),
        'awards': parse_awards(row.get('Awards', '')),
        'height': row.get('Height', '').strip(),
        'eye_color': row.get('Eye Colour', '').strip(),
        'tattoo': parse_yes_no(row.get('Tattoo', '')),
        'skin_tone': row.get('Skin Tone', '').strip(),
        'city': city,
        'language_spoken': parse_delimited(row.get('Languages Spoken', '')),
        'performance_language': parse_delimited(row.get('Performance Languages', '')),
        'availabilities': build_availabilities(row),
        'known_for': parse_delimited(row.get('Known For', '')),
        'skills': parse_delimited(row.get('Skills', '')),
        'state': CITY_STATE.get(city, ''),
        'advance_required': row.get('Advance Required', '').strip(),
        'negotiable': parse_yes_no(row.get('Negotiable', '')),
    }

    return talent


def find_header_row(rows: list[list[str]]) -> tuple[int, list[str]]:
    for index, row in enumerate(rows):
        joined = ' '.join(str(cell).strip().lower() for cell in row)
        if 'artist name' in joined and 'category' in joined:
            width = max(len(row), 32)
            headers = [row[i].strip() if i < len(row) else '' for i in range(width)]
            return index, headers
    raise ValueError('Could not find header row in Excel sheet')


def main() -> None:
    if not XLSX.exists():
        raise FileNotFoundError(f'Missing Excel file: {XLSX}')

    rows = read_xlsx_rows(XLSX)
    header_index, headers = find_header_row(rows)

    talents: list[dict] = []
    for values in rows[header_index + 1 :]:
        talent = row_to_talent_data(headers, values)
        if talent is not None:
            talents.append(talent)

    OUT_DIR.mkdir(parents=True, exist_ok=True)

    TALENTS_OUT.write_text(
        json.dumps(talents, indent=2, ensure_ascii=False) + '\n',
        encoding='utf-8',
    )

    print(f'Exported {len(talents)} talents → {TALENTS_OUT}')


if __name__ == '__main__':
    main()
