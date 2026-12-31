/// <summary>Geteilter Zustand der Atlas-Suche im Editor: letzte Suche, Leiste, Verlauf und Suche über
/// Dateien.</summary>
/// <remarks>
/// Zustand der Atlas-Suche im Editor (#877, #878, #893), geteilt von Leiste, Zeichner, Zähler, Suche über Dateien,
/// Schritten und Ersetzen: letzte Suche, offene Leiste, Stand beim Öffnen, Verlauf und die Suche über Dateien.
/// TAtlasIdeSearch (Commands) legt ihn in Install an und räumt ihn in Uninstall ab. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Search.Find.Hosting.Session;

interface

uses
  System.SysUtils,
  Vcl.ExtCtrls,
  Atlas.IDE.Search.Find.Hosting.Bar,
  Atlas.IDE.Search.Find.Hosting.Texts,
  Atlas.IDE.Search.Find.Hosting.HistoryFile,
  Atlas.IDE.Search.Find.Contract;

type
  /// <summary>Suche über Dateien (#893): Ergebnisse, Schlüssel der Suche, Stand und was danach kommt.</summary>
  TAtlasIdeSearchFilesState = record
    List: IAtlasReplaceList;
    Key: string;
    Done: Boolean;
    Listed: Boolean;
    After: TProc;
    // Pause im Tippen, nach der die Suche beginnt.
    Timer: TTimer;
  end;

  TAtlasIdeSearchSession = class
  public class var
    Last: TAtlasSearchQuery;
    // Steigt bei jeder neuen Suche; Teil des Schlüssels des Zeichners.
    Version: Integer;
    // Leiste der laufenden Suche und Stand beim Öffnen.
    Bar: TAtlasSearchBar;
    Origin: TAtlasSearchPos;
    Selection: TAtlasSearchArea;
    FileName: string;
    Highlight: Boolean;
    // Schlüssel der zuletzt im Reiter „Atlas-Suche“ gelisteten Suche in einer Datei.
    ListedKey: string;
    // Zähler der Suche im Verlauf (#2289) zur letzten Suche; '' ohne begonnene Suche. Setzt TAtlasIdeSearchVcsHistory.
    HistoryCounter: string;
    Histories: TAtlasIdeSearchHistories;
    Files: TAtlasIdeSearchFilesState;
  public
    /// <summary>Schreibt AText in die Meldungsansicht (TAtlasFindServices.Message).</summary>
    class procedure Say(const AText: string); static;
    /// <summary>Meldung in der Leiste bis zur nächsten Suche.</summary>
    class procedure Notice(const AText: string); static;
    /// <summary>Hinweis in der offenen Leiste (Notice), sonst in den Meldungen (Say).</summary>
    class procedure Tell(const AText: string); static;
    /// <summary>Neue Suche für den Zeichner; der oberste Editor zeichnet neu.</summary>
    class procedure Repaint; static;
    /// <summary>Ist eine Leiste offen und sichtbar?</summary>
    class function BarOpen: Boolean; static;
    /// <summary>Text im Ersetzen-Feld der aktuellen Leiste; leer ohne Leiste.</summary>
    class function ReplaceText: string; static;
    /// <summary>Speichert die Verläufe, falls es sie gibt.</summary>
    class procedure SaveHistories; static;
    /// <summary>Schlüssel der Suche AQuery über Dateien.</summary>
    class function FilesKey(const AQuery: TAtlasSearchQuery): string; static;
    /// <summary>Gehört die Suche über Dateien (laufend oder fertig) zur letzten Suche?</summary>
    class function FilesCurrent: Boolean; static;
    /// <summary>„1 Datei“, „3 Dateien“.</summary>
    class function Plural(ACount: Integer; AOne, AMany: TAtlasFindTextId): string; static;
    /// <summary>Zusatz „Bezeichner“ für Titel, wenn die letzte Suche nur Bezeichner findet.</summary>
    class function IdentifierMode: string; static;
    /// <summary>Zusatz „Bezeichner“ für Titel einer Suche mit AQuery.</summary>
    class function IdentifierModeOf(const AQuery: TAtlasSearchQuery): string; static;
    /// <summary>„n Treffer in m Dateien“ der Suche über Dateien im Format AId.</summary>
    class function FilesCounter(AId: TAtlasFindTextId): string; static;
    /// <summary>Abfrage einer festgehaltenen Liste (#2292) für den Editor mit AFileName: Eine Auswahl gilt nur in
    /// ihrer Datei, sonst die ganze Unit.</summary>
    class function PresetFor(const APreset: TAtlasSearchQuery; const AFileName: string): TAtlasSearchQuery; static;
  end;

implementation

uses
  ToolsAPI,
  Atlas.Text.PathKeys,
  Atlas.IDE.Search.Find.Hosting.Editor,
  Atlas.IDE.Search.Find.Hosting.Services;

{ TAtlasIdeSearchSession }

class procedure TAtlasIdeSearchSession.Say(const AText: string);
var
  mWriter: TProc<string>;
begin
  mWriter := FindMessageWriter();
  if Assigned(mWriter) then
  begin
    mWriter(AText);
  end;
end;

class procedure TAtlasIdeSearchSession.Notice(const AText: string);
begin
  if Bar <> nil then
  begin
    Bar.SetNotice(AText);
  end;
end;

class procedure TAtlasIdeSearchSession.Tell(const AText: string);
begin
  if BarOpen then
  begin
    Notice(AText);
  end
  else
  begin
    Say(AText);
  end;
end;

class procedure TAtlasIdeSearchSession.Repaint;
var
  mView: IOTAEditView;
begin
  Inc(Version);
  if TAtlasIdeSearchEditor.TopView(mView) then
  begin
    mView.Paint;
  end;
end;

class function TAtlasIdeSearchSession.BarOpen: Boolean;
begin
  Result := (Bar <> nil) and Bar.Visible;
end;

class function TAtlasIdeSearchSession.ReplaceText: string;
begin
  Result := '';
  if Bar <> nil then
  begin
    Result := Bar.ReplaceText;
  end;
end;

class procedure TAtlasIdeSearchSession.SaveHistories;
begin
  if Histories <> nil then
  begin
    Histories.Save;
  end;
end;

class function TAtlasIdeSearchSession.FilesKey(const AQuery: TAtlasSearchQuery): string;
begin
  Result := AQuery.FilesKey;
end;

class function TAtlasIdeSearchSession.FilesCurrent: Boolean;
begin
  Result := (Files.List <> nil) and FindLogic.SpansFiles(Last.Scope) and (Files.Key = FilesKey(Last));
end;

class function TAtlasIdeSearchSession.Plural(ACount: Integer; AOne, AMany: TAtlasFindTextId): string;
begin
  if ACount = 1 then
  begin
    Result := TAtlasFindStrings.Text(AOne);
  end
  else
  begin
    Result := TAtlasFindStrings.Text(AMany);
  end;
end;

class function TAtlasIdeSearchSession.IdentifierMode: string;
begin
  Result := IdentifierModeOf(Last);
end;

class function TAtlasIdeSearchSession.IdentifierModeOf(const AQuery: TAtlasSearchQuery): string;
begin
  Result := '';
  if AQuery.Options.Value then
  begin
    // Wert (#2607): „(Wert 15790320 ($F0F0F0))“, damit man sieht, wie die Eingabe gelesen wurde.
    if FindValues <> nil then
    begin
      Result := TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchListValue, [FindValues.Display(AQuery.Text)]);
    end;
  end
  else if AQuery.Options.Identifier then
  begin
    Result := TAtlasFindStrings.Text(TAtlasFindTextId.SearchListIdentifier);
  end;
end;

class function TAtlasIdeSearchSession.FilesCounter(AId: TAtlasFindTextId): string;
var
  mFiles: Integer;
begin
  mFiles := Length(Files.List.Results);
  Result := TAtlasFindStrings.Fmt(AId, [Files.List.HitCount, mFiles,
    Plural(mFiles, TAtlasFindTextId.SearchFileOne, TAtlasFindTextId.SearchFileMany)]);
end;

class function TAtlasIdeSearchSession.PresetFor(const APreset: TAtlasSearchQuery;
  const AFileName: string): TAtlasSearchQuery;
begin
  Result := APreset;
  if (Result.Scope = TAtlasSearchScope.Selection) and not TPathKeys.Same(Result.FileName, AFileName) then
  begin
    Result.Scope := TAtlasSearchScope.UnitFile;
  end;
  Result.FileName := AFileName;
end;

end.
