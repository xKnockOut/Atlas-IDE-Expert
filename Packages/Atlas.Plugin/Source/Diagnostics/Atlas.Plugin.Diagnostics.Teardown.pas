/// <summary>Abbau beim Entladen in Schritten; eine Ausnahme bricht den Abbau nicht ab.</summary>
/// <remarks>
/// Abbau beim Entladen in Schritten (#886): Jeder Schritt läuft für sich; eine
/// Ausnahme bricht den Abbau nicht ab. Endete Unregister beim ersten
/// Fehler, etwa wenn die IDE Atlas mitten im Gruppen-Build entlädt, blieben
/// Notifier, Fenster-Hooks und Ereignisse der alten Instanz angemeldet, und die
/// IDE stürzte beim Beenden in fremdem Speicher ab; „Atlas entladen“ fehlte im
/// Protokoll. In der Zusammenfassung stehen nur Schritt und Ausnahmeklasse;
/// die Ausnahme selbst geht mit Stacktrace an TReporting.Failed (die Sicherung
/// schreibt sie gekennzeichnet ins Protokoll): Ohne den Ort blieb etwa eine
/// Zugriffsverletzung beim Abbau nicht zuzuordnen.
/// </remarks>
unit Atlas.Plugin.Diagnostics.Teardown;

interface

uses
  System.SysUtils;

type
  TAtlasTeardown = record
  private
    FFailures: TArray<string>;
  public
    /// <summary>Leerer Abbau ohne Fehler.</summary>
    class function Create: TAtlasTeardown; static;
    /// <summary>AStep ausführen; eine Ausnahme wird als „AName: Klasse“ vermerkt, mit Stacktrace an
    /// TReporting.Failed gemeldet und nicht weitergereicht.</summary>
    procedure Step(const AName: string; const AStep: TProc);
    /// <summary>Fehler eines anderen Abbaus (etwa der Feature-Tabelle) übernehmen.</summary>
    procedure AddFailures(const AFailures: TArray<string>);
    /// <summary>Fehlgeschlagene Schritte in Reihenfolge, je „Name: Klasse“.</summary>
    function Failures: TArray<string>;
    /// <summary>„keine“ bzw. die fehlgeschlagenen Schritte mit Komma getrennt.</summary>
    function Summary: string;
  end;

implementation

uses
  Atlas.Text.Reporting;

{ TAtlasTeardown }

class function TAtlasTeardown.Create: TAtlasTeardown;
begin
  Result.FFailures := nil;
end;

procedure TAtlasTeardown.Step(const AName: string; const AStep: TProc);
begin
  try
    if Assigned(AStep) then
    begin
      AStep();
    end;
  except
    on E: Exception do
    begin
      FFailures := FFailures + [AName + ': ' + E.ClassName];
      TReporting.Failed('Abbau ' + AName, E); // german-ok Protokoll
    end;
  end;
end;

procedure TAtlasTeardown.AddFailures(const AFailures: TArray<string>);
begin
  FFailures := FFailures + AFailures;
end;

function TAtlasTeardown.Failures: TArray<string>;
begin
  Result := FFailures;
end;

function TAtlasTeardown.Summary: string;
begin
  if Length(FFailures) = 0 then
  begin
    Result := 'keine';
  end
  else
  begin
    Result := string.Join(', ', FFailures);
  end;
end;

end.
