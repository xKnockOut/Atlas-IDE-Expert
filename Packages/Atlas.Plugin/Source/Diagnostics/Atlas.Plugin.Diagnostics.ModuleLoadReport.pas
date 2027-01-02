/// <summary>Abschnitt „Hauptthread je Modul“ für Diagnosepaket und Bericht.</summary>
/// <remarks>
/// Abschnitt „Hauptthread je Modul“ (#3925) für das Diagnosepaket und „Bericht
/// kopieren“, ohne VCL: Text zeigt die cTopModules teuersten Module der letzten
/// 60 Sekunden, die übrigen in einer Sammelzeile, und die Zeit, die Atlas
/// insgesamt im Hauptthread lag; Json enthält alle Module mit allen Zahlen für
/// die Auswertung (analyze_report). Zeiten im Text in ms mit Punkt, im JSON in
/// µs. Anonym: nur Namen von Modulen und Methoden, Zeiten und Anzahlen.
/// </remarks>
unit Atlas.Plugin.Diagnostics.ModuleLoadReport;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.ModuleLoad;

type
  TAtlasModuleLoadReport = record
  public const
    /// <summary>So viele Module nennt der Text einzeln.</summary>
    cTopModules = 10;
  public
    /// <summary>Abschnitt als Markdown-Tabelle, Überschrift zuerst.</summary>
    class function Text(const ASnapshot: TAtlasModuleLoadSnapshot): string; static;
    /// <summary>Alle Module als JSON-Objekt (windowSeconds, slowUs, menusCounted, modules).</summary>
    class function Json(const ASnapshot: TAtlasModuleLoadSnapshot): string; static;
    /// <summary>Beschriftung der Sammelzeile; Platzhalter: Anzahl der Module.</summary>
    class function RestCaption: string; static;
    /// <summary>Gesamtzeile; Platzhalter: Sekunden mit Punkt, Länge des Fensters.</summary>
    class function TotalCaption: string; static;
    /// <summary>Zeile ohne gemessenen Eintrag.</summary>
    class function EmptyCaption: string; static;
    /// <summary>Gesamtzeile zu ASnapshot: Zeit von Atlas im Hauptthread und Länge des Fensters; zählen offene
    /// Kontextmenüs mit, steht das dahinter.</summary>
    class function TotalLine(const ASnapshot: TAtlasModuleLoadSnapshot): string; static;
    /// <summary>Was die Messung nicht enthält: das Zeichnen im Editor (#4309).</summary>
    class function DrawingNote: string; static;
    /// <summary>Name der Zeile: das Modul oder die Beschriftung der Sammelzeile.</summary>
    class function RowCaption(const ARow: TAtlasModuleLoadRow): string; static;
    /// <summary>Häufigster Eintrag der Zeile mit Anzahl; '' ohne.</summary>
    class function FrequentText(const ARow: TAtlasModuleLoadRow): string; static;
  end;

implementation

uses
  System.Classes,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Plugin.Diagnostics.ModuleLoadView,
  Atlas.Plugin.Localization.Language;

{$SCOPEDENUMS ON}

type
  /// <summary>Benutzertexte dieser Unit (#1458).</summary>
  TModuleLoadText = (Heading, Columns, Empty, Rest, Total, Menus, Drawing);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TModuleLoadText] of TAtlasUiText = (
    (De: '### Hauptthread je Modul (ms, Spitzen ab %d ms)'; En: '### Main thread per module (ms, peaks from %d ms)'),
    (De: 'Modul | letzte %d s | Anzahl | Spitzen | seit Start | häufigster Eintrag | teuerster Eintrag';
     En: 'Module | last %d s | count | peaks | since start | most frequent entry | most expensive entry'),
    (De: 'Noch kein Eintrag gemessen.'; En: 'No entry measured yet.'),
    (De: 'übrige %d Module'; En: 'other %d modules'),
    (De: 'Atlas gesamt %s s von %d s im Hauptthread.'; En: 'Atlas total %s s of %d s on the main thread.'),
    (De: ' Offene Kontextmenüs zählen mit (Plugin-Zeiten nicht gemessen).';
     En: ' Open context menus count (plugin times not measured).'),
    (De: 'Ohne das Zeichnen im Editor.'; En: 'Without painting in the editor.'));

  /// <summary>Zeile: Modul, Fenster, Anzahl, Spitzen, seit Start, häufigster, teuerster Eintrag.</summary>
  cRow = '%s | %s | %d | %d | %s | %s | %s';
  cUsPerMs = 1000;

function Invariant: TFormatSettings;
begin
  Result := FormatSettings;
  Result.DecimalSeparator := '.';
  Result.ThousandSeparator := ',';
end;

/// <summary>µs als ms mit einer Nachkommastelle und Punkt.</summary>
function Ms(AUs: Int64): string;
begin
  Result := FormatFloat('0.0', AUs / cUsPerMs, Invariant);
end;

function RowLine(const ARow: TAtlasModuleLoadRow): string;
var
  mCostly: string;
begin
  mCostly := '';
  if ARow.Costly.Name <> '' then
  begin
    mCostly := Format('%s (%s)', [ARow.Costly.Name, Ms(ARow.Costly.TotalUs)]);
  end;
  Result := Format(cRow, [TAtlasModuleLoadReport.RowCaption(ARow), Ms(ARow.Window.TotalUs), ARow.Window.Calls,
    ARow.Window.Slow, Ms(ARow.Total.TotalUs), TAtlasModuleLoadReport.FrequentText(ARow), mCostly]);
end;

procedure AddRows(ALines: TStrings; const ASnapshot: TAtlasModuleLoadSnapshot);
var
  mRow: TAtlasModuleLoadRow;
begin
  ALines.Add(cTexts[TModuleLoadText.Columns].Fmt([ASnapshot.WindowSeconds]));
  // Ohne die Trennzeile zeigt GitHub die Tabelle als Fließtext.
  ALines.Add('--- | --- | --- | --- | --- | --- | ---');
  for mRow in TAtlasModuleLoadView.Top(ASnapshot.Rows, TAtlasModuleLoadReport.cTopModules) do
  begin
    ALines.Add(RowLine(mRow));
  end;
  ALines.Add('');
  ALines.Add(TAtlasModuleLoadReport.TotalLine(ASnapshot));
end;

function EntryJson(const AEntry: TAtlasEntryLoad): TJSONObject;
begin
  Result := TJSONObject.Create;
  TJsonBuild.AddText(Result, 'name', AEntry.Name);
  TJsonBuild.AddNumber(Result, 'calls', AEntry.Calls);
  TJsonBuild.AddNumber(Result, 'totalUs', AEntry.TotalUs);
  TJsonBuild.AddNumber(Result, 'maxUs', AEntry.MaxUs);
end;

function RowJson(const ARow: TAtlasModuleLoadRow): TJSONObject;
begin
  Result := TJSONObject.Create;
  TJsonBuild.AddText(Result, 'module', ARow.Module);
  TJsonBuild.AddNumber(Result, 'windowUs', ARow.Window.TotalUs);
  TJsonBuild.AddNumber(Result, 'windowCalls', ARow.Window.Calls);
  TJsonBuild.AddNumber(Result, 'windowSlow', ARow.Window.Slow);
  TJsonBuild.AddNumber(Result, 'totalUs', ARow.Total.TotalUs);
  TJsonBuild.AddNumber(Result, 'totalCalls', ARow.Total.Calls);
  TJsonBuild.AddNumber(Result, 'totalSlow', ARow.Total.Slow);
  TJsonBuild.AddNumber(Result, 'maxUs', ARow.MaxUs);
  Result.AddPair('frequent', EntryJson(ARow.Frequent));
  Result.AddPair('costly', EntryJson(ARow.Costly));
end;

{ TAtlasModuleLoadReport }

class function TAtlasModuleLoadReport.Text(const ASnapshot: TAtlasModuleLoadSnapshot): string;
var
  mLines: TStringList;
begin
  mLines := TStringList.Create;
  try
    mLines.Add(cTexts[TModuleLoadText.Heading].Fmt([ASnapshot.SlowUs div cUsPerMs]));
    mLines.Add('');
    if Length(ASnapshot.Rows) = 0 then
    begin
      mLines.Add(EmptyCaption);
    end
    else
    begin
      AddRows(mLines, ASnapshot);
    end;
    Result := mLines.Text;
  finally
    mLines.Free;
  end;
end;

class function TAtlasModuleLoadReport.Json(const ASnapshot: TAtlasModuleLoadSnapshot): string;
var
  mRoot: TJSONObject;
  mModules: TJSONArray;
  mRow: TAtlasModuleLoadRow;
begin
  mRoot := TJSONObject.Create;
  TJsonBuild.AddNumber(mRoot, 'windowSeconds', ASnapshot.WindowSeconds);
  TJsonBuild.AddNumber(mRoot, 'slowUs', ASnapshot.SlowUs);
  TJsonBuild.AddFlag(mRoot, 'menusCounted', ASnapshot.MenusCounted);
  mModules := TJSONArray.Create;
  mRoot.AddPair('modules', mModules);
  for mRow in ASnapshot.Rows do
  begin
    mModules.AddElement(RowJson(mRow));
  end;
  Result := TJsonBuild.TextAndFree(mRoot);
end;

class function TAtlasModuleLoadReport.RestCaption: string;
begin
  Result := cTexts[TModuleLoadText.Rest].Text;
end;

class function TAtlasModuleLoadReport.TotalCaption: string;
begin
  Result := cTexts[TModuleLoadText.Total].Text;
end;

class function TAtlasModuleLoadReport.EmptyCaption: string;
begin
  Result := cTexts[TModuleLoadText.Empty].Text;
end;

class function TAtlasModuleLoadReport.TotalLine(const ASnapshot: TAtlasModuleLoadSnapshot): string;
begin
  Result := Format(TotalCaption, [FormatFloat('0.0', TAtlasModuleLoadView.WindowUs(ASnapshot.Rows) /
    (cUsPerMs * cUsPerMs), Invariant), ASnapshot.WindowSeconds]);
  if ASnapshot.MenusCounted then
  begin
    Result := Result + cTexts[TModuleLoadText.Menus].Text;
  end;
end;

class function TAtlasModuleLoadReport.DrawingNote: string;
begin
  Result := cTexts[TModuleLoadText.Drawing].Text;
end;

class function TAtlasModuleLoadReport.RowCaption(const ARow: TAtlasModuleLoadRow): string;
begin
  Result := ARow.Module;
  if ARow.Others > 0 then
  begin
    Result := Format(RestCaption, [ARow.Others]);
  end;
end;

class function TAtlasModuleLoadReport.FrequentText(const ARow: TAtlasModuleLoadRow): string;
begin
  Result := '';
  if ARow.Frequent.Name <> '' then
  begin
    Result := Format('%s (%d)', [ARow.Frequent.Name, ARow.Frequent.Calls]);
  end;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.Plugin.Diagnostics.ModuleLoadReport', cTexts);

end.
