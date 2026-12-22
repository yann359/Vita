"""Rebuild the bundled catalog from USDA SR Legacy (CC0). python Scripts/catalog.py file.zip"""
import csv, io, json, hashlib, sys, zipfile
from pathlib import Path

raw = Path(sys.argv[1]).read_bytes()
assert hashlib.sha256(raw).hexdigest() == 'b80817294b8850530aaedf2e515c02593b1824f763a0ff356e5c2081643e6fd0'
archive = zipfile.ZipFile(io.BytesIO(raw))

def table(name):
    key = next(k for k in archive.namelist() if k.endswith('/'+name+'.csv'))
    return csv.DictReader(io.TextIOWrapper(archive.open(key),encoding='utf8'))

groups = {
'主食':"""169757 米饭|白米饭|大米饭|rice|white rice
169756 生大米|大米
169704 糙米饭|brown rice
168871 熟小米
168914 熟米粉|米线|rice noodles
168917 熟藜麦|quinoa
169762 熟鸡蛋面（加盐）|面条|面|noodles
168928 熟意大利面|意面|pasta|spaghetti
172688 全麦面包|whole wheat bread
174924 白面包|面包|bread
173904 干燕麦片|燕麦|oats
169999 熟甜玉米|玉米|corn
170440 水煮土豆|土豆|potato
168484 水煮红薯|红薯|sweet potato""",
'蛋奶豆':"""173424 水煮蛋|鸡蛋|煮鸡蛋|水煮鸡蛋|egg|boiled egg
171287 生鸡蛋
173423 煎蛋|荷包蛋|fried egg
172187 炒蛋|炒鸡蛋|scrambled eggs
172217 全脂牛奶|牛奶|milk
171284 全脂原味酸奶|酸奶|yogurt
172446 原味豆浆|豆浆|soy milk
172476 普通豆腐（石膏）|豆腐|tofu
172475 硬豆腐（石膏）|北豆腐
169283 水煮毛豆|毛豆|edamame
172421 熟小扁豆
175194 熟红腰豆""",
'肉与水产':"""167812 生五花肉
168256 炖猪肩肉（带脂）|炖猪肉|pork
168249 生猪里脊
168250 烤猪里脊|熟瘦猪肉
171477 烤鸡胸肉|鸡胸肉|chicken breast|roast chicken
171478 炖鸡胸肉|水煮鸡胸
172389 炖鸡腿肉|鸡腿肉
172411 烤鸭肉（去皮）|烤鸭|roast duck
171794 煎牛肉末（九成瘦）|熟牛肉末|ground beef
174030 生牛肉末（九成瘦）
171971 熟虾仁|虾|虾仁|shrimp|prawn
175167 生三文鱼
175168 烤三文鱼|三文鱼|salmon
175177 烤罗非鱼|罗非鱼|tilapia""",
'蔬菜':"""170391 熟小白菜|青菜|小白菜|上海青|油菜|bok choy
169980 熟大白菜|白菜|大白菜
169976 熟卷心菜|包菜|圆白菜|cabbage
168463 熟菠菜|菠菜|spinach
169967 熟西兰花|西兰花|花椰菜|broccoli
170394 熟胡萝卜|胡萝卜|carrot
170457 生西红柿|西红柿|番茄|tomato
168409 带皮黄瓜|黄瓜|cucumber
169249 生菜|lettuce
168437 熟香菇|香菇|shiitake
169229 熟茄子|茄子|eggplant
170397 熟菜花|菜花|cauliflower
170108 生红甜椒|红椒|bell pepper
170000 生洋葱|洋葱|onion
169230 生大蒜|蒜|garlic
169231 生姜|姜|ginger
168449 熟南瓜|南瓜|pumpkin
169988 生芹菜|芹菜|celery""",
'水果与坚果':"""171688 带皮苹果|苹果|apple
173944 香蕉|banana
167765 西瓜|watermelon
169097 橙子|橙|orange
174683 葡萄|grape|grapes
169910 芒果|mango
171711 蓝莓|blueberry
167762 草莓|strawberry
168153 猕猴桃|奇异果|kiwi
169118 梨|pear
169124 菠萝|凤梨|pineapple
171705 牛油果|鳄梨|avocado
169928 黄桃|peach
170567 巴旦木|杏仁|almond
170187 核桃|walnut
173806 烤花生|花生|peanut""",
'油与调味':"""171411 大豆油|食用油|豆油
171413 橄榄油|olive oil
171016 芝麻油|香油
171410 花生油
173468 食盐|盐|salt
169655 白砂糖|糖|白糖|sugar
174277 酱油|生抽|soy sauce
172237 白醋|醋
173410 有盐黄油|黄油|butter
169640 蜂蜜|honey""",
'饮品':"""171890 黑咖啡|咖啡|coffee
171917 绿茶|茶|tea
174852 可乐|cola
169098 鲜橙汁|橙汁|orange juice""",
'餐馆参考':"""167668 素炒饭|炒饭|fried rice
167676 宫保鸡丁|宫爆鸡丁|kung pao chicken
167677 素菜捞面
168072 牛肉炒蔬菜|青菜炒牛肉
168080 虾仁炒蔬菜
168082 咕咾肉|糖醋肉
168083 鸡肉炒面|炒面
170693 原味牛肉汉堡|汉堡|hamburger|burger
170317 芝士披萨|披萨|pizza
170698 薯条|french fries|fries"""}
foods = {}
names = {r['fdc_id']:r['description'] for r in table('food')}
for group, lines in groups.items():
    for line in lines.splitlines():
        fid, terms = line.split(' ',1)
        name, *aliases = terms.split('|')
        foods[fid] = dict(id=fid,name=name,aliases=aliases,category=group,source=names[fid],values={})
units = dict(g='1003 1005 1004 1079 2000 1258',mg='1253 1165 1166 1175 1162 1109 1087 1089 1095 1090 1092 1093 1091 1098',ug='1106 1178 1114 1185 1190 1103 1100',kcal='1008')
expected = {i:unit for unit,ids in units.items() for i in ids.split()}
actual = {r['id']:r['unit_name'].lower() for r in table('nutrient')}
assert all(actual[i]==unit for i,unit in expected.items())
for r in table('food_nutrient'):
    fid, key = r['fdc_id'], r['nutrient_id']
    if fid in foods and key in expected and r['amount']:
        foods[fid]['values'][key] = float(r['amount'])
assert all('1008' in f['values'] for f in foods.values())
Path('Vita/Resources/Foods.json').write_text(json.dumps(list(foods.values()),ensure_ascii=False,indent=2)+'\n',encoding='utf8')
print(len(foods), foods['169757'])
