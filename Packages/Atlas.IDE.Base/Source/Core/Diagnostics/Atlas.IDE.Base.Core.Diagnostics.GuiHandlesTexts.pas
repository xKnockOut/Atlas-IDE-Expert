/// <summary>Texte der Speicheranzeige der IDE auf Deutsch und Englisch: Zeile, Tooltip, Hinweis.</summary>
/// <remarks>
/// Texte zur Speicheranzeige (#4010): Zahlen folgen der Sprache der Oberfläche (8 214 bzw. 8,214). Ohne Grenze des
/// Adressraums (64-Bit-IDE) stehen nur die belegten GB da. Ohne VCL.</remarks>
unit Atlas.IDE.Base.Core.Diagnostics.GuiHandlesTexts;

interface

uses
  Atlas.Plugin.Diagnostics.GuiHandles,
  Atlas.IDE.Base.Core.Diagnostics.HandleTrace;

type
{$SCOPEDENUMS ON}
  /// <summary>Texte der Speicheranzeige; Platzhalter wie Format.</summary>
  TAtlasGuiHandlesTextId = (LineBounded, LineUnbounded, Handles, HoverTitle, SpaceBounded, SpaceUnbounded, Share, Since,
    Growth, WarnTitle, WarnText, Threshold);
{$SCOPEDENUMS OFF}

  /// <summary>Texte zu einem Messwert.</summary>
  TAtlasGuiHandlesTexts = class
  private
    /// <summary>„GDI 6 314 von 10 000“.</summary>
    class function Usage(const AName: string; AValue, ALimit: Integer): string; static;
    /// <summary>Zeile des Tooltips zu GDI bzw. USER: Stand, Anteil und Zuwachs seit AStartedAt.</summary>
    class function HoverUsage(const AName: string; AValue, ALimit, APercent, AStart: Integer;
      AStartedAt: TDateTime): string; static;
    /// <summary>Letzte Zeile des Tooltips mit den Fenstern AGrowth, höchstens drei.</summary>
    class function GrowthLine(const AGrowth: TArray<TAtlasHandleGrowth>): string; static;
  public
    /// <summary>Text AId ohne Platzhalter in der Sprache der Oberfläche.</summary>
    class function Caption(AId: TAtlasGuiHandlesTextId): string; static;
    /// <summary>Zeile im Fenster des Statusfelds.</summary>
    class function Line(const AHandles: TAtlasGuiHandles): string; static;
    /// <summary>Kurztext über der Schwelle, z. B. „GDI 82 %“: der höhere Anteil.</summary>
    class function Summary(const AHandles: TAtlasGuiHandles): string; static;
    /// <summary>Tooltip: Adressraum, GDI, USER mit Zuwachs seit AStart (gemessen um AStartedAt) und die Fenster
    /// AGrowth.</summary>
    class function Hover(const AHandles, AStart: TAtlasGuiHandles; AStartedAt: TDateTime;
      const AGrowth: TArray<TAtlasHandleGrowth>): string; static;
    /// <summary>Titel des Hinweises.</summary>
    class function WarnTitle: string; static;
    /// <summary>Text des Hinweises: Stand der knapperen Art und was zu tun ist.</summary>
    class function WarnText(const AHandles: TAtlasGuiHandles): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Language;

const
  cTexts: array[TAtlasLanguage, TAtlasGuiHandlesTextId] of string = (
    ('Speicher: %s von %s GB · ',
     'Speicher: %s GB · ',
     '%s %s von %s',
     'Speicher der IDE',
     'Adressraum %s von %s GB, größter freier Block %s MB',
     'Adressraum %s GB',
     '%s (%d %%)',
     '%s  ↑ %s seit %s',
     'Zuwachs je Öffnen und Schließen: %s',
     'Handles der IDE werden knapp',
     'Die IDE belegt %s von %s %s-Objekten (%d %%). An der Grenze zeichnet sie schwarze Flächen und kann keine ' +
     'Fenster mehr anlegen: jetzt speichern und die IDE neu starten.',
     'Schwelle …'),
    ('Memory: %s of %s GB · ',
     'Memory: %s GB · ',
     '%s %s of %s',
     'Memory of the IDE',
     'Address space %s of %s GB, largest free block %s MB',
     'Address space %s GB',
     '%s (%d %%)',
     '%s  ↑ %s since %s',
     'Growth per opening and closing: %s',
     'The IDE is running out of handles',
     'The IDE uses %s of %s %s objects (%d %%). At the limit it paints black areas and can no longer create ' +
     'windows: save now and restart the IDE.',
     'Threshold …'));
  cGdi = 'GDI';
  cUser = 'USER';
  cSeparator = ' · ';
  cShortShare = '%s %d %%';
  cWindowGrowth = ' %s +%d';
  // So viele Fenster nennt der Tooltip.
  cShownWindows = 3;
  cMore = ', …';

/// <summary>Oberfläche auf Englisch?</summary>
function English: Boolean;
begin
  Result := TAtlasTextLanguage.Current = TAtlasLanguage.English;
end;

/// <summary>Text AId mit AArgs in der Sprache der Oberfläche.</summary>
function Fmt(AId: TAtlasGuiHandlesTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasTextLanguage.Current, AId], AArgs);
end;

/// <summary>Zahl in der Schreibweise der Oberfläche.</summary>
function Number(AValue: Integer): string;
begin
  Result := TAtlasGuiHandles.Number(AValue, English);
end;

/// <summary>Größe in GB in der Schreibweise der Oberfläche.</summary>
function Gigabytes(AMb: Int64): string;
begin
  Result := TAtlasGuiHandles.Gigabytes(AMb, English);
end;

{ TAtlasGuiHandlesTexts }

class function TAtlasGuiHandlesTexts.Caption(AId: TAtlasGuiHandlesTextId): string;
begin
  Result := cTexts[TAtlasTextLanguage.Current, AId];
end;

class function TAtlasGuiHandlesTexts.Usage(const AName: string; AValue, ALimit: Integer): string;
begin
  Result := Fmt(TAtlasGuiHandlesTextId.Handles, [AName, Number(AValue), Number(ALimit)]);
end;

class function TAtlasGuiHandlesTexts.Line(const AHandles: TAtlasGuiHandles): string;
begin
  if AHandles.Bounded then
  begin
    Result := Fmt(TAtlasGuiHandlesTextId.LineBounded, [Gigabytes(AHandles.UsedMb), Gigabytes(AHandles.TotalMb)]);
  end
  else
  begin
    Result := Fmt(TAtlasGuiHandlesTextId.LineUnbounded, [Gigabytes(AHandles.UsedMb)]);
  end;
  Result := Result + Usage(cGdi, AHandles.Gdi, AHandles.GdiLimit) + cSeparator +
    Usage(cUser, AHandles.User, AHandles.UserLimit);
end;

class function TAtlasGuiHandlesTexts.Summary(const AHandles: TAtlasGuiHandles): string;
begin
  if AHandles.UserPercent > AHandles.GdiPercent then
  begin
    Result := Format(cShortShare, [cUser, AHandles.UserPercent]);
  end
  else
  begin
    Result := Format(cShortShare, [cGdi, AHandles.GdiPercent]);
  end;
end;

class function TAtlasGuiHandlesTexts.HoverUsage(const AName: string; AValue, ALimit, APercent, AStart: Integer;
  AStartedAt: TDateTime): string;
begin
  Result := Fmt(TAtlasGuiHandlesTextId.Share, [Usage(AName, AValue, ALimit), APercent]);
  if AValue > AStart then
  begin
    Result := Fmt(TAtlasGuiHandlesTextId.Since, [Result, Number(AValue - AStart),
      FormatDateTime('hh":"nn', AStartedAt)]);
  end;
end;

class function TAtlasGuiHandlesTexts.GrowthLine(const AGrowth: TArray<TAtlasHandleGrowth>): string;
var
  mTexts: TArray<string>;
  mText: string;
  mGrowth: TAtlasHandleGrowth;
begin
  mTexts := nil;
  for mGrowth in Copy(AGrowth, 0, cShownWindows) do
  begin
    mText := mGrowth.Name;
    if mGrowth.Gdi > 0 then
    begin
      mText := mText + Format(cWindowGrowth, [cGdi, mGrowth.Gdi]);
    end;
    if mGrowth.User > 0 then
    begin
      mText := mText + Format(cWindowGrowth, [cUser, mGrowth.User]);
    end;
    mTexts := mTexts + [mText];
  end;
  mText := string.Join(', ', mTexts);
  if Length(AGrowth) > cShownWindows then
  begin
    mText := mText + cMore;
  end;
  Result := Fmt(TAtlasGuiHandlesTextId.Growth, [mText]);
end;

class function TAtlasGuiHandlesTexts.Hover(const AHandles, AStart: TAtlasGuiHandles; AStartedAt: TDateTime;
  const AGrowth: TArray<TAtlasHandleGrowth>): string;
var
  mSpace: string;
begin
  if AHandles.Bounded then
  begin
    mSpace := Fmt(TAtlasGuiHandlesTextId.SpaceBounded, [Gigabytes(AHandles.UsedMb), Gigabytes(AHandles.TotalMb),
      Number(Integer(AHandles.LargestFreeMb))]);
  end
  else
  begin
    mSpace := Fmt(TAtlasGuiHandlesTextId.SpaceUnbounded, [Gigabytes(AHandles.UsedMb)]);
  end;
  Result := Caption(TAtlasGuiHandlesTextId.HoverTitle) + sLineBreak + mSpace + sLineBreak +
    HoverUsage(cGdi, AHandles.Gdi, AHandles.GdiLimit, AHandles.GdiPercent, AStart.Gdi, AStartedAt) + sLineBreak +
    HoverUsage(cUser, AHandles.User, AHandles.UserLimit, AHandles.UserPercent, AStart.User, AStartedAt);
  if AGrowth <> nil then
  begin
    Result := Result + sLineBreak + GrowthLine(AGrowth);
  end;
end;

class function TAtlasGuiHandlesTexts.WarnTitle: string;
begin
  Result := Caption(TAtlasGuiHandlesTextId.WarnTitle);
end;

class function TAtlasGuiHandlesTexts.WarnText(const AHandles: TAtlasGuiHandles): string;
begin
  if AHandles.UserPercent > AHandles.GdiPercent then
  begin
    Result := Fmt(TAtlasGuiHandlesTextId.WarnText, [Number(AHandles.User), Number(AHandles.UserLimit), cUser,
      AHandles.UserPercent]);
  end
  else
  begin
    Result := Fmt(TAtlasGuiHandlesTextId.WarnText, [Number(AHandles.Gdi), Number(AHandles.GdiLimit), cGdi,
      AHandles.GdiPercent]);
  end;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.IDE.Base.Core.Diagnostics.GuiHandlesTexts', cTexts[TAtlasLanguage.German],
    cTexts[TAtlasLanguage.English]);

end.
