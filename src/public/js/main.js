(function(){
  // CTA modal
  const m = document.getElementById('orderModal');
  const form = document.getElementById('orderForm');
  const resBox = document.getElementById('orderResult');
  const pid = document.getElementById('productId');
  document.querySelectorAll('[data-open-order]').forEach(btn=>{
    btn.addEventListener('click', ()=>{
      pid && (pid.value = btn.getAttribute('data-product') || '');
      m && (m.hidden = false);
    });
  });
  m?.querySelector('[data-close]')?.addEventListener('click', ()=> m.hidden = true);
  form?.addEventListener('submit', async (e)=>{
    e.preventDefault();
    const data = new FormData(form);
    const payload = Object.fromEntries(data.entries());
    const r = await fetch('/api/order', {
      method:'POST',
      headers: { 'Content-Type':'application/json' },
      body: JSON.stringify(payload)
    });
    const j = await r.json();
    if (j.ok) {
      resBox.textContent = 'Buyurtmangiz qabul qilindi. Admin ko‘rib chiqadi.';
      form.reset(); setTimeout(()=> m.hidden = true, 1200);
    } else {
      resBox.textContent = 'Xatolik. Ma’lumotlarni tekshiring.';
    }
  });

  // Simple Gallery Slider
  const g = document.querySelector('[data-gallery]');
  if (g) {
    const imgs = Array.from(g.querySelectorAll('.gallery__img'));
    if (imgs.length > 1) {
      let i = 0;
      const dots = Array.from(g.querySelectorAll('.gallery__dots .dot'));
      const show = (idx)=> {
        imgs.forEach((im,k)=> im.classList.toggle('is-active', k===idx));
        dots.forEach((d,k)=> d.classList.toggle('active', k===idx));
        i = idx;
      };
      g.querySelector('[data-g-prev]')?.addEventListener('click', ()=> show((i-1+imgs.length)%imgs.length));
      g.querySelector('[data-g-next]')?.addEventListener('click', ()=> show((i+1)%imgs.length));
      dots.forEach(btn=>{
        btn.addEventListener('click', ()=> show(Number(btn.getAttribute('data-g-dot'))));
      });
    }
  }
})();
