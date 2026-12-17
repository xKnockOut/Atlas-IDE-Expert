/// <summary>Logik und Dienste der Atlas-Suche für die Teile des Fensters.</summary>
/// <remarks>
/// Atlas-Suche: Logik (IAtlasFindLogic) und Dienste von Base für die Teile des
/// Fensters. Die Komposition setzt sie beim Start der Suche und nimmt sie beim
/// Stopp zurück; Leiste, Editor, Trefferliste und Ersetzen fragen sie hier ab.</remarks>
unit Atlas.IDE.Search.Find.Hosting.Services;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.MultiCarets,
  Atlas.IDE.Base.Foundation.FormLocate,
  Atlas.IDE.Search.Find.Contract,
  Atlas.IDE.Search.Find.Contract.FormPlaces;

type
  TAtlasFindServices = record
    Logic: IAtlasFindLogic;
    /// <summary>Suche nach Werten (#2607).</summary>
    Values: IAtlasValueSearch;
    /// <summary>Regex-Bausteine für die Menüs der Leiste (#2293).</summary>
    Snippets: IAtlasRegexSnippets;
    /// <summary>Text einer Datei, wie ihn die IDE gerade hat (offener Puffer, sonst die Platte).</summary>
    CurrentText: TFunc<string, string>;
    /// <summary>Orte von Treffern in Formulardateien (#2291).</summary>
    FormPlaces: IAtlasFormPlaces;
    /// <summary>Designer, der Formular-Treffer zeigt; nil ohne Modul Designer (#2291).</summary>
    FormLocate: TFunc<IAtlasFormLocate>;
    /// <summary>Festgehaltene Trefferlisten (#2292).</summary>
    KeptLists: IAtlasSearchKeptLists;
    /// <summary>Mehrfachmarken eines anderen Moduls (#2284); je Aufruf neu gefragt, nil ohne.</summary>
    MultiCarets: TFunc<IAtlasMultiCarets>;
  end;

/// <summary>Logik und Dienste setzen; Default(TAtlasFindServices) nimmt sie zurück.</summary>
procedure UseFindServices(const AServices: TAtlasFindServices);
/// <summary>Logik der Suche; nil vor UseFindServices.</summary>
function FindLogic: IAtlasFindLogic;
/// <summary>Suche nach Werten (#2607); nil vor UseFindServices.</summary>
function FindValues: IAtlasValueSearch;
/// <summary>Regex-Bausteine (#2293); nil vor UseFindServices.</summary>
function FindSnippets: IAtlasRegexSnippets;
/// <summary>Aktueller Text von AFileName; '' ohne Dienst.</summary>
function FindCurrentText(const AFileName: string): string;
/// <summary>Orte in Formulardateien; nil vor UseFindServices.</summary>
function FindFormPlaces: IAtlasFormPlaces;
/// <summary>Designer für Formular-Treffer; nil ohne Dienst oder Modul.</summary>
function FindFormLocate: IAtlasFormLocate;
/// <summary>Festgehaltene Trefferlisten (#2292); nil vor UseFindServices.</summary>
function FindKeptLists: IAtlasSearchKeptLists;
/// <summary>Mehrfachmarken (#2284); nil ohne Dienst oder ohne Anbieter (Modul Editor nicht geladen).</summary>
function FindMultiCarets: IAtlasMultiCarets;

implementation

var
  GServices: TAtlasFindServices;

procedure UseFindServices(const AServices: TAtlasFindServices);
begin
  GServices := AServices;
end;

function FindLogic: IAtlasFindLogic;
begin
  Result := GServices.Logic;
end;

function FindValues: IAtlasValueSearch;
begin
  Result := GServices.Values;
end;

function FindSnippets: IAtlasRegexSnippets;
begin
  Result := GServices.Snippets;
end;

function FindCurrentText(const AFileName: string): string;
begin
  Result := '';
  if Assigned(GServices.CurrentText) then
  begin
    Result := GServices.CurrentText(AFileName);
  end;
end;

function FindFormPlaces: IAtlasFormPlaces;
begin
  Result := GServices.FormPlaces;
end;

function FindFormLocate: IAtlasFormLocate;
begin
  Result := nil;
  if Assigned(GServices.FormLocate) then
  begin
    Result := GServices.FormLocate();
  end;
end;

function FindKeptLists: IAtlasSearchKeptLists;
begin
  Result := GServices.KeptLists;
end;

function FindMultiCarets: IAtlasMultiCarets;
begin
  Result := nil;
  if Assigned(GServices.MultiCarets) then
  begin
    Result := GServices.MultiCarets();
  end;
end;

initialization

finalization
  GServices := Default(TAtlasFindServices);

end.
