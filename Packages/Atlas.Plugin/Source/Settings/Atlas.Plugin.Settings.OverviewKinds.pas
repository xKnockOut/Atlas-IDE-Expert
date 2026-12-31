/// <summary>Arten der Übersichtsleiste für editor.overviewRulerKinds lesen und schreiben.</summary>
/// <remarks>
/// Arten der Übersichtsleiste (#519) für editor.overviewRulerKinds:
/// kommagetrennte Namen ("diagnostics,search,changes,breakpoints,bookmarks,
/// cursor"); unbekannte fallen weg, die Reihenfolge ist fest. Bereinigt wird der
/// Wert in Atlas.IDE.Editor.Overview.Hosting.Settings; die Marken selbst rechnet
/// Atlas.IDE.Editor.Overview.Hosting.Layout.
/// </remarks>
unit Atlas.Plugin.Settings.OverviewKinds;

interface

type
{$SCOPEDENUMS ON}
  TAtlasOverviewKind = (Diagnostics, Search, Changes, Breakpoints, Bookmarks, Cursor);
{$SCOPEDENUMS OFF}
  TAtlasOverviewKinds = set of TAtlasOverviewKind;

  TAtlasOverviewKindNames = class
  public const
    cAll = [TAtlasOverviewKind.Diagnostics, TAtlasOverviewKind.Search, TAtlasOverviewKind.Changes,
      TAtlasOverviewKind.Breakpoints, TAtlasOverviewKind.Bookmarks, TAtlasOverviewKind.Cursor];
  public
    /// <summary>Name der Art AKind, wie er in der Einstellung steht.</summary>
    class function Name(AKind: TAtlasOverviewKind): string; static;
    /// <summary>Arten aus dem kommagetrennten Text AText; unbekannte Namen fallen weg.</summary>
    class function Parse(const AText: string): TAtlasOverviewKinds; static;
    /// <summary>Arten AKinds als kommagetrennter Text in fester Reihenfolge.</summary>
    class function Text(AKinds: TAtlasOverviewKinds): string; static;
    /// <summary>Bekannte Namen in fester Reihenfolge, ohne Doppelte.</summary>
    class function Normalize(const AText: string): string; static;
  end;

implementation

uses
  System.SysUtils;

const
  cNames: array[TAtlasOverviewKind] of string = ('diagnostics', 'search', 'changes', 'breakpoints', 'bookmarks',
    'cursor');

{ TAtlasOverviewKindNames }

class function TAtlasOverviewKindNames.Name(AKind: TAtlasOverviewKind): string;
begin
  Result := cNames[AKind];
end;

class function TAtlasOverviewKindNames.Parse(const AText: string): TAtlasOverviewKinds;
var
  mPart: string;
  mKind: TAtlasOverviewKind;
begin
  Result := [];
  for mPart in AText.Split([',', ';', ' ']) do
  begin
    for mKind := Low(TAtlasOverviewKind) to High(TAtlasOverviewKind) do
    begin
      if SameText(Trim(mPart), cNames[mKind]) then
      begin
        Include(Result, mKind);
      end;
    end;
  end;
end;

class function TAtlasOverviewKindNames.Text(AKinds: TAtlasOverviewKinds): string;
var
  mKind: TAtlasOverviewKind;
begin
  Result := '';
  for mKind := Low(TAtlasOverviewKind) to High(TAtlasOverviewKind) do
  begin
    if mKind in AKinds then
    begin
      if Result <> '' then
      begin
        Result := Result + ',';
      end;
      Result := Result + cNames[mKind];
    end;
  end;
end;

class function TAtlasOverviewKindNames.Normalize(const AText: string): string;
begin
  Result := Text(Parse(AText));
end;

end.
