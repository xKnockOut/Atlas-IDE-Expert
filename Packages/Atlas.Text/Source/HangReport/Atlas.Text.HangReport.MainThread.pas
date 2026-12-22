/// <summary>Schreibt den Abschnitt „Hauptthread je Modul“ aus main-thread.json des Diagnosepakets (#3925) als
/// Markdown, deutsch oder englisch, für die Auswertung (MCP analyze_report).</summary>
/// <remarks>
/// Die Datei schreibt das Plugin (Atlas.Plugin.Diagnostics.ModuleLoadReport.Json): windowSeconds, slowUs,
/// menusCounted (offene Kontextmenüs zählen mit) und je Modul Zeiten in µs, das teuerste zuerst. Der Abschnitt zeigt
/// die ersten cTopModules mit Zeit im Fenster und seit Start, Spitzen und längstem Eintrag, die übrigen in einer
/// Zeile, darunter die Zeit von Atlas insgesamt.
/// Zeiten in ms mit Punkt. Unbekannte und fehlende Felder schaden nicht.</remarks>
unit Atlas.Text.HangReport.MainThread;

interface

type
  /// <summary>Abschnitt „Hauptthread je Modul“ des Hängerberichts.</summary>
  THangMainThread = class
  public const
    /// <summary>So viele Module stehen einzeln in der Tabelle.</summary>
    cTopModules = 10;
  public
    /// <summary>Überschrift und Tabelle zu AJson; ohne Module oder bei unlesbarem Text ein Satz statt der Tabelle.
    /// </summary>
    class function Section(const AJson: string; AEnglish: Boolean): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.StrUtils,
  Atlas.Text.Json;

type
  /// <summary>Ein Text in beiden Sprachen (Atlas.Text kennt Atlas.Common und damit TAtlasText nicht).</summary>
  THangText = record
    De: string;
    En: string;
  end;

{$SCOPEDENUMS ON}
  TMainThreadTextId = (Title, Header, Rest, Total, Menus, Empty, Unreadable);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TMainThreadTextId] of THangText = (
    (De: '### Hauptthread je Modul'; En: '### Main thread per module'),
    (De: '| Modul | letzte %d s (ms) | Spitzen ab %d ms | seit Start (ms) | längster (ms) | häufigster Eintrag | ' +
      'teuerster Eintrag |';
     En: '| Module | last %d s (ms) | Peaks from %d ms | since start (ms) | longest (ms) | most frequent entry | ' +
      'most expensive entry |'),
    (De: 'Übrige Module: %d, zusammen %s ms.'; En: 'Other modules: %d, together %s ms.'),
    (De: 'Atlas gesamt %s ms von %d s im Hauptthread.'; En: 'Atlas total %s ms of %d s on the main thread.'),
    (De: 'Offene Kontextmenüs zählen mit (Plugin-Zeiten nicht gemessen).';
     En: 'Open context menus count (plugin times not measured).'),
    (De: 'Kein Eintrag gemessen.'; En: 'No entry measured.'),
    (De: 'Die Datei mit den Zeiten je Modul ist nicht lesbar.';
     En: 'The file with the times per module cannot be read.'));
  cRule = '|---|--:|--:|--:|--:|---|---|';
  cUsPerMs = 1000;

/// <summary>Text AId in der gewählten Sprache.</summary>
function Say(AEnglish: Boolean; AId: TMainThreadTextId): string;
begin
  Result := IfThen(AEnglish, cTexts[AId].En, cTexts[AId].De);
end;

/// <summary>AUs (µs) in ms mit einer Nachkommastelle und Punkt.</summary>
function Ms(AUs: Int64): string;
begin
  Result := Format('%.1f', [AUs / cUsPerMs], TFormatSettings.Invariant);
end;

/// <summary>Eintrag AName des Moduls mit AValue in Klammern; '' ohne.</summary>
function EntryOf(AModule: TJSONObject; const AName, AValue: string): string;
begin
  Result := TJsonRead.Text(TJsonRead.Obj(AModule, AName), 'name');
  if Result <> '' then
  begin
    Result := Format('%s (%s)', [Result, AValue]);
  end;
end;

/// <summary>Zeile der Tabelle zu einem Modul.</summary>
function RowOf(AModule: TJSONObject): string;
begin
  Result := Format('| %s | %s | %d | %s | %s | %s | %s |', [TJsonRead.Text(AModule, 'module'),
    Ms(TJsonRead.Int64Or(AModule, 'windowUs', 0)), TJsonRead.Int(AModule, 'windowSlow'),
    Ms(TJsonRead.Int64Or(AModule, 'totalUs', 0)), Ms(TJsonRead.Int64Or(AModule, 'maxUs', 0)),
    EntryOf(AModule, 'frequent', IntToStr(TJsonRead.Int(TJsonRead.Obj(AModule, 'frequent'), 'calls'))),
    EntryOf(AModule, 'costly', Ms(TJsonRead.Int64Or(TJsonRead.Obj(AModule, 'costly'), 'totalUs', 0)) + ' ms')]);
end;

/// <summary>Tabelle der Module AModules und die Zeilen darunter.</summary>
procedure AddModules(ALines: TStrings; ARoot: TJSONObject; const AModules: TArray<TJSONObject>; AEnglish: Boolean);
var
  mIndex, mSeconds: Integer;
  mUs, mRestUs, mAllUs: Int64;
begin
  mSeconds := TJsonRead.Int(ARoot, 'windowSeconds');
  ALines.Add(Format(Say(AEnglish, TMainThreadTextId.Header), [mSeconds,
    TJsonRead.Int64Or(ARoot, 'slowUs', 0) div cUsPerMs]));
  ALines.Add(cRule);
  mRestUs := 0;
  mAllUs := 0;
  for mIndex := 0 to High(AModules) do
  begin
    mUs := TJsonRead.Int64Or(AModules[mIndex], 'windowUs', 0);
    Inc(mAllUs, mUs);
    if mIndex < THangMainThread.cTopModules then
    begin
      ALines.Add(RowOf(AModules[mIndex]));
    end
    else
    begin
      Inc(mRestUs, mUs);
    end;
  end;
  ALines.Add('');
  if Length(AModules) > THangMainThread.cTopModules then
  begin
    ALines.Add(Format(Say(AEnglish, TMainThreadTextId.Rest), [Length(AModules) - THangMainThread.cTopModules,
      Ms(mRestUs)]));
  end;
  ALines.Add(Format(Say(AEnglish, TMainThreadTextId.Total), [Ms(mAllUs), mSeconds]));
  if TJsonRead.Flag(ARoot, 'menusCounted') then
  begin
    ALines.Add(Say(AEnglish, TMainThreadTextId.Menus));
  end;
end;

{ THangMainThread }

class function THangMainThread.Section(const AJson: string; AEnglish: Boolean): string;
var
  mLines: TStringList;
  mRoot: TJSONObject;
  mModules: TArray<TJSONObject>;
begin
  mRoot := TJsonRead.ParseObject(AJson);
  mLines := TStringList.Create;
  try
    mLines.Add(Say(AEnglish, TMainThreadTextId.Title));
    mLines.Add('');
    mModules := TJsonRead.Objects(mRoot, 'modules');
    if mRoot = nil then
    begin
      mLines.Add(Say(AEnglish, TMainThreadTextId.Unreadable));
    end
    else if mModules = nil then
    begin
      mLines.Add(Say(AEnglish, TMainThreadTextId.Empty));
    end
    else
    begin
      AddModules(mLines, mRoot, mModules, AEnglish);
    end;
    Result := mLines.Text.TrimRight;
  finally
    mLines.Free;
    mRoot.Free;
  end;
end;

end.
