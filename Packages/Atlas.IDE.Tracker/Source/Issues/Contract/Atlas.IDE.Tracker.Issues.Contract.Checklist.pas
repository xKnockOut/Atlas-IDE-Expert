/// <summary>Vertrag der Checklisten in Issues: Punkt und Fortschritt, gemeinsam für Logik und Fenster.</summary>
/// <remarks>
/// Typen der Checklisten in Issues (#1274): Punkt und Fortschritt, gemeinsam für Logik und Fenster.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Checklist;

interface

uses
  System.SysUtils;

type
  /// <summary>Aufgabenpunkt einer Beschreibung.</summary>
  TAtlasChecklistItem = record
    /// <summary>Nummer unter den Punkten der Beschreibung, ab 0 (wie das Kästchen in der Vorschau).</summary>
    Index: Integer;
    /// <summary>Zeile im Text, ab 0; Zeilenenden CRLF, LF und CR zählen je als ein Umbruch.</summary>
    Line: Integer;
    /// <summary>Letzte Zeile des Punkts samt Fortsetzungszeilen.</summary>
    LastLine: Integer;
    /// <summary>Die Zeile wie im Text, ohne Zeilenende.</summary>
    LineText: string;
    /// <summary>Markdown hinter dem Kästchen (mit Fortsetzungszeilen, Umbrüche als #10).</summary>
    Text: string;
    Checked: Boolean;
    /// <summary>Listenebene ab 1.</summary>
    Level: Integer;
  end;

  /// <summary>Fortschritt einer Checkliste.</summary>
  TAtlasChecklistProgress = record
    Done: Integer;
    Total: Integer;
    /// <summary>Mindestens ein Punkt.</summary>
    function Any: Boolean;
    /// <summary>"3/5"; '' ohne Punkte.</summary>
    function Text: string;
    /// <summary>Fortschritt mit ADone erledigten von ATotal Punkten.</summary>
    class function Create(ADone, ATotal: Integer): TAtlasChecklistProgress; static;
  end;

implementation

function TAtlasChecklistProgress.Any: Boolean;
begin
  Result := Total > 0;
end;

function TAtlasChecklistProgress.Text: string;
begin
  Result := '';
  if Any then
  begin
    Result := IntToStr(Done) + '/' + IntToStr(Total);
  end;
end;

class function TAtlasChecklistProgress.Create(ADone, ATotal: Integer): TAtlasChecklistProgress;
begin
  Result.Done := ADone;
  Result.Total := ATotal;
end;

end.
