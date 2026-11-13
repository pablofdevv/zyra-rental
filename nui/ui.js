let currentRentalId = null;
let categoryData = [];
let categoriesEnabled = true;
let searchTimeout = null;

// Cache DOM elements
let $interactContainer, $keyEl, $textEl, $mainContainer, $rentalName, $tabsHolder, $vehiclesHolder, $searchInput;
let $timerHud, $hudVehName, $hudClock, $cancelPrompt, $cancelText;

$(document).ready(function() {
    $interactContainer = $("#asccochi-interact-container");
    $keyEl = $("#asccochi-key-el");
    $textEl = $("#asccochi-text-el");
    $mainContainer = $("#asccochi-main-container");
    $rentalName = $("#asccochi-rental-name");
    $tabsHolder = $("#asccochi-tabs-holder");
    $vehiclesHolder = $("#asccochi-vehicles-holder");
    $searchInput = $("#asccochi-search");

    $timerHud = $("#asccochi-timer-hud");
    $hudVehName = $("#asccochi-hud-veh-name");
    $hudClock = $("#asccochi-hud-clock");
    $cancelPrompt = $("#asccochi-cancel-prompt");
    $cancelText = $(".asccochi-cancel-text");
});

window.addEventListener('message', function(event) {
    let data = event.data;
    
    if (data.action === "update3DHint") {
        if (data.visible) {
            $interactContainer.css({
                top: (data.y * 100) + "%",
                left: (data.x * 100) + "%"
            }).show();
            
            if (data.title) {
                $(".asccochi-interact-title").text(data.title);
            }
            $keyEl.toggle(!!data.showKey);
            $textEl.toggle(!!data.showText);
        } else {
            $interactContainer.hide();
        }
    }

    if (data.action === "updateRentalHUD") {
        if (data.visible) {
            $timerHud.show();
            if (data.vehName) $hudVehName.text(data.vehName.toUpperCase());
            if (data.clock) $hudClock.text(data.clock);
            if (data.canCancel !== undefined) {
                $cancelPrompt.toggle(!!data.canCancel);
            }
            if (data.cancelText) {
                $cancelText.text(data.cancelText);
            }
        } else {
            $timerHud.hide();
        }
    }
    
    if (data.action === "open") {
        currentRentalId = data.rentalId;
        categoryData = data.categories || [];
        categoriesEnabled = data.enableCategories;
        
        $interactContainer.hide();
        $rentalName.text(data.rentalName || "ALQUILER DE VEHÍCULOS");
        $searchInput.val('');

        if (data.locales) {
            if (data.locales.search) $searchInput.attr('placeholder', data.locales.search);
        }

        $mainContainer.show();
        
        requestAnimationFrame(() => {
            $mainContainer.addClass("active");
        });
        
        if (categoriesEnabled) {
            $tabsHolder.show();
            buildTabs(data.locales);
        } else {
            $tabsHolder.hide();
            renderCombinedList("", data.locales);
        }
    }
});

function buildTabs(locales) {
    let html = categoryData.map((cat, idx) => `
        <div class="asccochi-tab ${idx === 0 ? 'active' : ''}" data-id="${idx}">
            <span>${(cat.label || '').toUpperCase()}</span>
        </div>
    `).join('');
    
    $tabsHolder.html(html);
    renderList(0, "", locales);
}

function renderList(idx, query = "", locales) {
    if (!categoryData[idx]) return;
    createCards(categoryData[idx].vehicles || [], query, locales);
}

function renderCombinedList(query = "", locales) {
    let allVehicles = [];
    for (let i = 0; i < categoryData.length; i++) {
        if (categoryData[i].vehicles) {
            allVehicles.push(...categoryData[i].vehicles);
        }
    }
    createCards(allVehicles, query, locales);
}

function createCards(vehicles, query, locales) {
    let cleanQuery = query.trim().toLowerCase();
    let rentText = (locales && locales.rent) ? locales.rent : "ALQUILAR";
    
    let html = vehicles.filter(veh => {
        if (!cleanQuery) return true;
        let matchName = veh.name && veh.name.toLowerCase().includes(cleanQuery);
        let matchBrand = veh.brand && veh.brand.toLowerCase().includes(cleanQuery);
        return matchName || matchBrand;
    }).map(veh => `
        <div class="asccochi-card">
            <div class="asccochi-left-info">
                <div class="asccochi-img-container">
                    <img src="${veh.image}" class="asccochi-img" onerror="this.src='images/default.png';">
                </div>
                <div class="asccochi-meta">
                    <span class="asccochi-name">${veh.name}</span>
                    <span class="asccochi-brand">${veh.brand}</span>
                </div>
            </div>
            <div class="asccochi-right-action">
                <div class="asccochi-price-tag">
                    <span class="asccochi-currency">$</span>
                    <span class="asccochi-amount">${(veh.price || 0).toLocaleString()}</span>
                </div>
                <button class="asccochi-btn" data-model="${veh.model}" data-price="${veh.price}">${rentText}</button>
            </div>
        </div>
    `).join('');

    $vehiclesHolder.html(html);
}

$(document).on('click', '.asccochi-tab', function() {
    $('.asccochi-tab').removeClass('active');
    $(this).addClass('active');
    renderList($(this).data('id'), $searchInput.val());
});

$(document).on('input', '#asccochi-search', function() {
    clearTimeout(searchTimeout);
    let val = $(this).val();
    searchTimeout = setTimeout(() => {
        if (categoriesEnabled) {
            let activeId = $('.asccochi-tab.active').data('id') || 0;
            renderList(activeId, val);
        } else {
            renderCombinedList(val);
        }
    }, 100);
});

$(document).on('click', '.asccochi-btn', function() {
    $.post(`https://${GetParentResourceName()}/rentVehicle`, JSON.stringify({
        model: $(this).data('model'),
        price: $(this).data('price'),
        rentalId: currentRentalId
    }));
    closePanel();
});

function closePanel() {
    $mainContainer.removeClass("active");
    setTimeout(() => {
        $mainContainer.hide();
        $.post(`https://${GetParentResourceName()}/close`, JSON.stringify({}));
    }, 280);
}

$(document).on('keyup keydown', function(e) {
    if (e.key === "Escape" || e.keyCode === 27 || e.which === 27) {
        closePanel();
    }
});