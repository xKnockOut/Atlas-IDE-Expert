/// <summary>Setzt nach einem abgefangenen Stapelüberlauf die Schutzseite des Threads neu, damit der nächste wieder als
/// EStackOverflow ankommt (#1094).</summary>
/// <remarks>
/// Framework-Feature "Diagnostics", Root: setzt nach einem abgefangenen
/// Stapelüberlauf die Schutzseite des Threads neu (#1094). Ohne sie beendet
/// Windows den Prozess beim nächsten Überlauf, statt eine EStackOverflow zu
/// melden. Die Arbeit macht _resetstkoflw der C-Laufzeit (msvcrt.dll); fehlt
/// die Funktion, bleibt alles wie bisher.</remarks>
unit Atlas.Windows.Diagnostics.StackGuard;

interface

uses
  Atlas.Text.TestSeam;

type
  TWindowsStackGuard = record
  public
    /// <summary>Trägt die Wiederherstellung in TStackGuard.Restore ein.</summary>
    class procedure Install; static;
    /// <summary>Nimmt sie wieder heraus (für Tests).</summary>
    [TestSeam]
    class procedure Uninstall; static;
    /// <summary>Setzt die Schutzseite des aktuellen Threads neu; False, wenn das nicht ging.</summary>
    class function ResetGuardPage: Boolean; static;
  end;

implementation

uses
  Winapi.Windows,
  Atlas.Common.Diagnostics.StackGuard;

type
  TResetStackOverflow = function: Integer; cdecl;

var
  ResetFunction: TResetStackOverflow;
  Looked: Boolean;

{ TWindowsStackGuard }

class procedure TWindowsStackGuard.Install;
begin
  TStackGuard.Restore :=
    procedure
    begin
      ResetGuardPage;
    end;
end;

class procedure TWindowsStackGuard.Uninstall;
begin
  TStackGuard.Restore := nil;
end;

class function TWindowsStackGuard.ResetGuardPage: Boolean;
var
  mModule: HMODULE;
begin
  if not Looked then
  begin
    mModule := LoadLibrary('msvcrt.dll');
    if mModule <> 0 then
    begin
      @ResetFunction := GetProcAddress(mModule, '_resetstkoflw');
    end;
    Looked := True;
  end;
  Result := Assigned(ResetFunction) and (ResetFunction() <> 0);
end;

end.
