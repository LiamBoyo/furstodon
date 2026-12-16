import { isHexColor, overlayStyle, safeColor, storyBackground } from './colors';

describe('story colours', () => {
  it('only accepts #rrggbb', () => {
    expect(isHexColor('#a1B2c3')).toBe(true);
    for (const value of [
      'red',
      '#fff',
      '#12345g',
      '#123456;',
      '#123456\n',
      'url(x)',
      null,
      undefined,
      123456,
    ]) {
      expect(isHexColor(value)).toBe(false);
    }
    expect(safeColor('url(https://example.com)', '#ffffff')).toBe('#ffffff');
  });

  it('builds solid and gradient backgrounds from checked values', () => {
    expect(
      storyBackground({
        background_color_from: '#112233',
        background_color_to: null,
        background_angle: 90,
      }),
    ).toBe('#112233');
    expect(
      storyBackground({
        background_color_from: '#112233',
        background_color_to: '#445566',
        background_angle: 90,
      }),
    ).toBe('linear-gradient(90deg, #112233, #445566)');
    expect(
      storyBackground({
        background_color_from: 'url(x)',
        background_color_to: 'url(y)',
        background_angle: 9999,
      }),
    ).toBe('#333333');
  });

  it('keeps the text band inside the frame', () => {
    expect(overlayStyle(150, 'bad')).toEqual({
      top: '100%',
      transform: 'translateY(-100%)',
      color: '#ffffff',
    });
    expect(overlayStyle(-5, '#000000').top).toBe('0%');
    expect(overlayStyle(null, '#000000').top).toBe('50%');
  });
});
