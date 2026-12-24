import { describe, it, expect } from 'vitest';

import {
  calculateDiscountedPrice,
  formatPhoneForWA,
  terbilang,
  formatCurrency
} from '../utils';

describe('Utility Function Testing', () => {

  it('menghitung diskon produk', () => {
    const result = calculateDiscountedPrice(
      10000,
      {
        percentage: 10,
        validUntil: '2099-12-31'
      }
    );

    expect(result).toBe(9000);
  });

  it('format nomor whatsapp', () => {
    const result = formatPhoneForWA('08123456789');
    expect(result).toBe('628123456789');
  });

  it('konversi angka ke terbilang', () => {
    const result = terbilang(1000);
    expect(result).toBe('Seribu');
  });

  it('format mata uang rupiah', () => {
    const result = formatCurrency(10000);
    expect(result).toContain('10.000');
  });

});