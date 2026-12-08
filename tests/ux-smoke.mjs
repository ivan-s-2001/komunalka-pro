import assert from 'node:assert/strict';
import { chromium } from 'playwright';
const browser=await chromium.launch({headless:true});
const context=await browser.newContext({viewport:{width:360,height:800},isMobile:true,hasTouch:true,deviceScaleFactor:1});
const page=await context.newPage();
const errors=[];page.on('pageerror',e=>errors.push(e.message));
const action=name=>page.locator('[data-action="'+name+'"]');
const field=name=>page.locator('[data-field="'+name+'"]');
async function openPeriod(period){
  await action('choose-period').first().click();
  await page.locator('#period-value').fill(period);
  await action('confirm-period').click();
}
async function waitSaved(){await page.waitForFunction(()=>document.querySelector('#save-status')?.textContent==='Сохранено на устройстве');}
async function assertFits(){
  assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1),'Horizontal overflow');
}
try{
  await page.goto(process.env.APP_URL||'http://127.0.0.1:8080/');
  await field('electricity.curr').waitFor();
  await openPeriod('2026-10');
  // Empty first month: the required setup fields must be accessible without extra taps.
  for(const [id,prev,curr,rate] of [['electricity','100','121','6,30'],['hotWater','10','16','110'],['coldWater','20','27','54,25']]){
    assert.equal(await field(id+'.prev').isVisible(),true);
    await field(id+'.prev').fill(prev);
    await field(id+'.rate').fill(rate);
    await field(id+'.curr').fill(curr);
  }
  await field('rent').fill('11500');
  assert.match(await page.locator('[data-summary="due"]').innerText(),/12\s672,05/);
  await assertFits();
  await action('save-share').click();
  await page.locator('#dialog[open]').waitFor();
  assert.match(await page.locator('#dialog-content').innerText(),/12\s672,05/);
  await page.locator('#dialog-close').click();
  await action('payment').click();
  await page.locator('#payment-value').fill('0');
  await action('confirm-payment').click();
  await page.locator('[data-dialog-feedback]').filter({hasText:'больше нуля'}).waitFor();
  await page.locator('#payment-value').fill('1000');
  await action('confirm-payment').click();
  await page.locator('#dialog[open]').waitFor({state:'hidden'});
  assert.match(await page.locator('[data-summary="due"]').innerText(),/11\s672,05/);
  await openPeriod('2026-11');
  assert.equal(await field('hotWater.prev').inputValue(),'16');
  assert.equal(await field('hotWater.rate').inputValue(),'110');
  assert.equal(await field('hotWater.prev').isVisible(),false);
  assert.equal(await field('rent').isVisible(),false);
  assert.equal(await page.locator('input[data-field$=".curr"]:visible').count(),3);
  await field('electricity.curr').fill('130');
  await field('hotWater.curr').fill('17');
  await field('coldWater.curr').fill('28');
  await waitSaved();
  await page.reload();
  await field('hotWater.curr').waitFor();
  assert.equal(await field('hotWater.curr').inputValue(),'17');
  await page.locator('[data-tab="history"]').click();
  assert.equal(await page.locator('.history-row').count(),2);
  await page.locator('[data-tab="settings"]').click();
  await assertFits();
  await page.emulateMedia({colorScheme:'dark'});
  await page.locator('[data-tab="month"]').click();
  await assertFits();
  assert.deepEqual(errors,[]);
  console.log('UX smoke: first setup, save/share, payment validation, monthly carry-forward, reload, history, responsive light/dark — passed');
}finally{await browser.close();}
