/// <summary>Warten auf eine Bedingung statt fester Wartezeit in DUnitX-Tests (#2408): TWait.ForCondition prüft in
/// kurzen Abständen, arbeitet dazwischen CheckSynchronize ab und meldet nach der Zeitgrenze mit Assert.Fail.
/// Vorlage zum Kopieren ins Testprojekt, frei verwendbar unter der MIT-Lizenz.</summary>
unit Atlas.Testing.Wait;

// Warten auf eine Bedingung statt fester Wartezeit in DUnitX-Tests (#2408). Ein Sleep(300) vor dem Assert,
// „bis der Hintergrund fertig ist“, ist zugleich langsam und wackelig: Auf einem belasteten Rechner reichen
// 300 ms nicht, auf einem schnellen sind sie verschenkt. Die Prüfregel dunitx-fixed-sleep meldet solche Stellen.
// Diese Unit ins Testprojekt kopieren (oder ihren Ordner in den Suchpfad aufnehmen); frei verwendbar unter der
// MIT-Lizenz.
//
//   uses Atlas.Testing.Wait;
//   …
//   mFixture.Check.Want;
//   TWait.ForCondition(
//     function: Boolean
//     begin
//       Result := mFixture.Check.Settled;
//     end, 5000, 'Prüfung kommt zur Ruhe');
//
// - Prüft die Bedingung gleich und danach in kurzen Abständen; meldet nach der Zeitgrenze mit Assert.Fail, worauf
//   gewartet wurde.
// - Arbeitet zwischen den Prüfungen die in den Hauptthread eingereihten Aufrufe ab (CheckSynchronize), damit
//   TThread.Synchronize und TThread.Queue aus Hintergrundthreads den Test nicht blockieren.
// Nur RTL und DUnitX, ohne Atlas-Packages; übersetzt mit Delphi 12 und neuer.

interface

uses
  System.SysUtils;

type
  TWait = record
  public const
    /// <summary>Abstand der Prüfungen in Millisekunden.</summary>
    cStepMs = 5;
  public
    /// <summary>Wartet, bis ACondition True liefert, höchstens ATimeoutMs Millisekunden; True, wenn sie erfüllt wurde.
    /// Ohne Fehlermeldung, für Tests, die selbst entscheiden.</summary>
    class function Reached(const ACondition: TFunc<Boolean>; ATimeoutMs: Integer): Boolean; static;
    /// <summary>Wartet, bis ACondition True liefert; nach ATimeoutMs Millisekunden scheitert der Test mit der Meldung
    /// „Zeitgrenze überschritten: AWhat“.</summary>
    class procedure ForCondition(const ACondition: TFunc<Boolean>; ATimeoutMs: Integer; const AWhat: string); static;
  end;

implementation

uses
  System.Classes,
  System.Diagnostics,
  DUnitX.TestFramework;

class function TWait.Reached(const ACondition: TFunc<Boolean>; ATimeoutMs: Integer): Boolean;
var
  mWatch: TStopwatch;
begin
  mWatch := TStopwatch.StartNew;
  Result := ACondition();
  while not Result and (mWatch.ElapsedMilliseconds < ATimeoutMs) do
  begin
    // Hauptthread-Einträge laufen lassen und höchstens cStepMs warten.
    CheckSynchronize(cStepMs);
    Result := ACondition();
  end;
end;

class procedure TWait.ForCondition(const ACondition: TFunc<Boolean>; ATimeoutMs: Integer; const AWhat: string);
begin
  if not Reached(ACondition, ATimeoutMs) then
  begin
    Assert.Fail(Format('Zeitgrenze überschritten (%d ms): %s', [ATimeoutMs, AWhat]));
  end;
end;

end.
