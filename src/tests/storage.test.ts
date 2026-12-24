import { describe, it, expect, beforeEach } from "vitest";

import {
  saveProducts,
  getProducts,
  saveStoreSettings,
  getStoreSettings,
  saveStaff,
  getStaff,
  clearAllData,
  saveTransaction,
  getTransactions,

  saveCashiers,
  getCashiers,

  saveOperationalCosts,
  getOperationalCosts,

  saveRestockRecord,
  getRestockRecords
} from "../storage";

describe("Modul Produk", () => {

  beforeEach(() => {
    localStorage.clear();
  });

  it("Modul Produk - menyimpan dan mengambil data produk", () => {
    const products = [
      {
        id: "P001",
        name: "Beras",
        stock: 10,
        price: 15000
      }
    ] as any;

    saveProducts(products);

    const result = getProducts();

    expect(result.length).toBe(1);
    expect(result[0].name).toBe("Beras");
  });

});

describe("Modul Pengaturan Toko", () => {

  beforeEach(() => {
    localStorage.clear();
  });

  it("Modul Pengaturan Toko - menyimpan profil toko", () => {

    const settings = {
      isSetupComplete: true,
      ownerName: "Arya",
      name: "Toko Arya",
      address: "Jember",
      phone: "08123",
      enableBarang: true,
      enableJasa: true,
      enableMakanan: true
    };

    saveStoreSettings(settings);

    const result = getStoreSettings();

    expect(result.name).toBe("Toko Arya");
  });

});

describe("Modul Staff", () => {

  beforeEach(() => {
    localStorage.clear();
  });

  it("Modul Staff - menyimpan data staff", () => {

    const staff = [
      {
        id: "S001",
        name: "Budi",
        roles: ["cashier"]
      }
    ] as any;

    saveStaff(staff);

    const result = getStaff();

    expect(result.length).toBe(1);
    expect(result[0].name).toBe("Budi");
  });

});

describe("Modul Data Management", () => {

  it("Modul Data Management - menghapus seluruh data", () => {

    localStorage.setItem("test", "123");

    clearAllData();

    expect(localStorage.length).toBe(0);

      });

});

describe("Modul Transaksi", () => {

  beforeEach(() => {
    localStorage.clear();
  });

  it("Modul Transaksi - menyimpan transaksi", () => {

    const trx = {
      id: "TRX001",
      items: [],
      subtotal: 10000,
      cartDiscount: 0,
      total: 10000,
      payment: 10000,
      change: 0
    } as any;

    saveTransaction(trx);

    const result = getTransactions();

    expect(result.length).toBe(1);
    expect(result[0].id).toBe("TRX001");
  });

});

describe("Modul Cashier", () => {

  beforeEach(() => {
    localStorage.clear();
  });

  it("Modul Cashier - menyimpan data kasir", () => {

    const cashiers = [
      {
        id: "K001",
        name: "Kasir 1"
      }
    ] as any;

    saveCashiers(cashiers);

    const result = getCashiers();

    expect(result.length).toBe(1);
  });

});

describe("Modul Operational Cost", () => {

  beforeEach(() => {
    localStorage.clear();
  });

  it("Modul Operational Cost - menyimpan biaya operasional", () => {

    const costs = [
      {
        id: "OP001",
        amount: 50000
      }
    ] as any;

    saveOperationalCosts(costs);

    const result = getOperationalCosts();

    expect(result.length).toBe(1);
  });

});

describe("Modul Restock", () => {

  beforeEach(() => {
    localStorage.clear();
  });

  it("Modul Restock - menyimpan data restock", () => {

    saveProducts([
      {
        id: "P001",
        stock: 10,
        costPrice: 1000,
        price: 2000
      }
    ] as any);

    saveRestockRecord({
      productId: "P001",
      quantity: 5,
      unitCost: 1200,
      newSellingPrice: 2500
    } as any);

    const result = getRestockRecords();

    expect(result.length).toBe(1);
  });

});