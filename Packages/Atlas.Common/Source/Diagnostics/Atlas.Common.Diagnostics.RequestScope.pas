/// <summary>Angaben einer laufenden Anfrage für das Diagnoselog (#647): Grund leerer Ergebnisse, Stufe der
/// Namensauflösung, Kontext.</summary>
/// <remarks>
/// Angaben einer laufenden Anfrage für das Diagnoselog (#647). Der Dispatcher
/// öffnet je Anfrage einen Bereich im Thread des Handlers; Features melden
/// darin, warum ein Ergebnis leer bleibt (Reason), an welcher Stufe die
/// Namensauflösung scheiterte (Resolve) und Kontext als Schlüssel=Wert.
/// Ohne offenen Bereich sind alle Aufrufe wirkungslos und kosten fast nichts.
///
/// Gemeldet werden nur feste Codes und Zahlen, nie Bezeichner oder Pfade.
///
/// Gegenstand und Regel (#1094): Wer mehrere Units prüft, nennt vor jeder Unit
/// ihr anonymes Kennzeichen (Subject, z. B. "unit#12"), die Regel-Engine vor
/// jeder Regel deren Kennung (CurrentRule). Endet die Anfrage mit einem Fehler,
/// stehen beide noch im Ergebnis und gehen als unit=/rule= ins Diagnoselog.
/// Scheitert nur eine Regel oder eine Unit und läuft die Anfrage weiter, halten
/// RuleFailed und UnitFailed das als failRule=/failUnit= fest.</remarks>
unit Atlas.Common.Diagnostics.RequestScope;

interface

uses
  System.SysUtils;

type
  TRequestNotes = record
    Reason: string;
    Resolve: string;
    Notes: TArray<string>;
    /// <summary>Zahl der Ergebnisse, wenn das Feature sie selbst meldet; -1 = aus der Antwort zählen.</summary>
    Count: Integer;
    /// <summary>Anonymes Kennzeichen der zuletzt begonnenen Unit, '' = keine offen.</summary>
    Subject: string;
    /// <summary>Kennung der zuletzt begonnenen Prüfregel, '' = keine offen.</summary>
    Rule: string;
  end;

  TRequestDiagnostics = record
  public
    /// <summary>Öffnet den Bereich für den aktuellen Thread; ein offener wird geleert.</summary>
    class procedure Open; static;
    /// <summary>Schließt den Bereich und liefert das Gesammelte.</summary>
    class function Close: TRequestNotes; static;
    /// <summary>Im aktuellen Thread ist ein Bereich offen.</summary>
    class function IsOpen: Boolean; static;
    /// <summary>Grundcode eines leeren Ergebnisses, z. B. "unitNotFound"; der letzte gilt.</summary>
    class procedure Reason(const ACode: string); static;
    /// <summary>Grundcode nur, wenn noch keiner gemeldet ist (allgemeiner Rückfall).</summary>
    class procedure DefaultReason(const ACode: string); static;
    /// <summary>Erste gescheiterte Stufe der Namensauflösung, z. B. "unitNotFound"; spätere zählen nicht.</summary>
    class procedure ResolveFailed(const AStep: string); static;
    /// <summary>Kontext als Schlüssel=Wert, z. B. Note('ctx', 'memberAccess'); gleiche Schlüssel ersetzen.</summary>
    class procedure Note(const AKey, AValue: string); overload; static;
    /// <summary>Wie oben mit der Zahl als Text.</summary>
    class procedure Note(const AKey: string; AValue: Integer); overload; static;
    /// <summary>Wie oben mit "true" oder "false".</summary>
    class procedure Note(const AKey: string; AValue: Boolean); overload; static;
    /// <summary>Zahl der Ergebnisse, wenn die Antwort sie nicht vollständig enthält (Teilergebnisse).</summary>
    class procedure ResultCount(ACount: Integer); static;
    /// <summary>Zählt den Wert zu AKey hoch, z. B. Increment('missingUnits').</summary>
    class procedure Increment(const AKey: string); static;
    /// <summary>Merkt ALabel unter AKey und AMs unter AKey + 'Ms', wenn AMs größer ist als die bisher
    /// gemerkte Dauer, z. B. Slowest('slowRule', 'hides-virtual', 2700) für die langsamste Prüfregel.</summary>
    class procedure Slowest(const AKey, ALabel: string; AMs: Integer); static;
    /// <summary>Anonymes Kennzeichen der Unit, die jetzt geprüft wird, z. B. "unit#12"; '' beendet sie.</summary>
    class procedure Subject(const ALabel: string); static;
    /// <summary>Kennung der Prüfregel, die jetzt läuft; '' beendet sie.</summary>
    class procedure CurrentRule(const ARuleId: string); static;
    /// <summary>Eine Regel ist an der aktuellen Unit gescheitert; die übrigen laufen weiter.
    /// Notiert failedRules, failRule, failRuleUnit und failRuleClass.</summary>
    class procedure RuleFailed(const ARuleId, AErrorClass: string); static;
    /// <summary>Die aktuelle Unit wurde nach einem Fehler übersprungen.
    /// Notiert failedUnits, failUnit und failUnitClass.</summary>
    class procedure UnitFailed(const AErrorClass: string); static;
    /// <summary>Die Regeln wurden für die aktuelle Unit übersprungen, weil ihr Baum zu tief ist.
    /// Notiert deepUnits, deepUnit und deepUnitDepth.</summary>
    class procedure TreeTooDeep(ADepth: Integer); static;
  end;

implementation

type
  TScope = class
    FNotes: TRequestNotes;
  end;

threadvar
  CurrentScope: TScope;

{ TRequestDiagnostics }

class procedure TRequestDiagnostics.Open;
begin
  if CurrentScope = nil then
  begin
    CurrentScope := TScope.Create;
  end;
  CurrentScope.FNotes := Default(TRequestNotes);
  CurrentScope.FNotes.Count := -1;
end;

class function TRequestDiagnostics.Close: TRequestNotes;
var
  mScope: TScope;
begin
  mScope := CurrentScope;
  CurrentScope := nil;
  if mScope = nil then
  begin
    Result := Default(TRequestNotes);
    Result.Count := -1;
    Exit;
  end;
  Result := mScope.FNotes;
  mScope.Free;
end;

class function TRequestDiagnostics.IsOpen: Boolean;
begin
  Result := CurrentScope <> nil;
end;

class procedure TRequestDiagnostics.Reason(const ACode: string);
begin
  if CurrentScope <> nil then
  begin
    CurrentScope.FNotes.Reason := ACode;
  end;
end;

class procedure TRequestDiagnostics.DefaultReason(const ACode: string);
begin
  if (CurrentScope <> nil) and (CurrentScope.FNotes.Reason = '') then
  begin
    CurrentScope.FNotes.Reason := ACode;
  end;
end;

class procedure TRequestDiagnostics.ResolveFailed(const AStep: string);
begin
  if (CurrentScope <> nil) and (CurrentScope.FNotes.Resolve = '') then
  begin
    CurrentScope.FNotes.Resolve := AStep;
  end;
end;

class procedure TRequestDiagnostics.Note(const AKey, AValue: string);
var
  mIndex: Integer;
  mEntry: string;
begin
  if CurrentScope = nil then
  begin
    Exit;
  end;
  mEntry := AKey + '=' + AValue;
  for mIndex := 0 to High(CurrentScope.FNotes.Notes) do
  begin
    if CurrentScope.FNotes.Notes[mIndex].StartsWith(AKey + '=') then
    begin
      CurrentScope.FNotes.Notes[mIndex] := mEntry;
      Exit;
    end;
  end;
  CurrentScope.FNotes.Notes := CurrentScope.FNotes.Notes + [mEntry];
end;

class procedure TRequestDiagnostics.Note(const AKey: string; AValue: Integer);
begin
  if CurrentScope <> nil then
  begin
    Note(AKey, IntToStr(AValue));
  end;
end;

class procedure TRequestDiagnostics.Note(const AKey: string; AValue: Boolean);
begin
  if CurrentScope = nil then
  begin
    Exit;
  end;
  if AValue then
  begin
    Note(AKey, 'true');
  end
  else
  begin
    Note(AKey, 'false');
  end;
end;

class procedure TRequestDiagnostics.ResultCount(ACount: Integer);
begin
  if CurrentScope <> nil then
  begin
    CurrentScope.FNotes.Count := ACount;
  end;
end;

class procedure TRequestDiagnostics.Increment(const AKey: string);
var
  mIndex: Integer;
begin
  if CurrentScope = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to High(CurrentScope.FNotes.Notes) do
  begin
    if CurrentScope.FNotes.Notes[mIndex].StartsWith(AKey + '=') then
    begin
      CurrentScope.FNotes.Notes[mIndex] := AKey + '=' +
        IntToStr(StrToIntDef(Copy(CurrentScope.FNotes.Notes[mIndex], Length(AKey) + 2, MaxInt), 0) + 1);
      Exit;
    end;
  end;
  CurrentScope.FNotes.Notes := CurrentScope.FNotes.Notes + [AKey + '=1'];
end;

class procedure TRequestDiagnostics.Slowest(const AKey, ALabel: string; AMs: Integer);
var
  mEntry: string;
  mKnown: Integer;
begin
  if CurrentScope = nil then
  begin
    Exit;
  end;
  mKnown := -1;
  for mEntry in CurrentScope.FNotes.Notes do
  begin
    if mEntry.StartsWith(AKey + 'Ms=') then
    begin
      mKnown := StrToIntDef(Copy(mEntry, Length(AKey) + 4, MaxInt), -1);
    end;
  end;
  if AMs <= mKnown then
  begin
    Exit;
  end;
  Note(AKey, ALabel);
  Note(AKey + 'Ms', AMs);
end;

class procedure TRequestDiagnostics.Subject(const ALabel: string);
begin
  if CurrentScope <> nil then
  begin
    CurrentScope.FNotes.Subject := ALabel;
  end;
end;

class procedure TRequestDiagnostics.CurrentRule(const ARuleId: string);
begin
  if CurrentScope <> nil then
  begin
    CurrentScope.FNotes.Rule := ARuleId;
  end;
end;

function CurrentSubject: string;
begin
  Result := CurrentScope.FNotes.Subject;
  if Result = '' then
  begin
    Result := '-';
  end;
end;

class procedure TRequestDiagnostics.RuleFailed(const ARuleId, AErrorClass: string);
begin
  if CurrentScope = nil then
  begin
    Exit;
  end;
  Increment('failedRules');
  Note('failRule', ARuleId);
  Note('failRuleUnit', CurrentSubject);
  Note('failRuleClass', AErrorClass);
end;

class procedure TRequestDiagnostics.UnitFailed(const AErrorClass: string);
begin
  if CurrentScope = nil then
  begin
    Exit;
  end;
  Increment('failedUnits');
  Note('failUnit', CurrentSubject);
  Note('failUnitClass', AErrorClass);
  // Die Regel ist mit der Unit erledigt; sonst nennte ein späterer Fehler die falsche.
  CurrentScope.FNotes.Rule := '';
end;

class procedure TRequestDiagnostics.TreeTooDeep(ADepth: Integer);
begin
  if CurrentScope = nil then
  begin
    Exit;
  end;
  Increment('deepUnits');
  Note('deepUnit', CurrentSubject);
  Note('deepUnitDepth', ADepth);
end;

end.
