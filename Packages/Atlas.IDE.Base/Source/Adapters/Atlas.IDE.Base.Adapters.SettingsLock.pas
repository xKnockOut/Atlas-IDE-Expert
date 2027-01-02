/// <summary>Sperre für alle IDEs beim Speichern der Plugin-Einstellungen.</summary>
/// <remarks>
/// Zwei IDEs benutzen dieselbe Registry und dieselbe settings.json. Speichert die eine genau zwischen Lesen und
/// Schreiben der anderen, ginge ihre Änderung verloren (#4347); ein benannter Mutex hält sie so lange auf. Erzeugt
/// nur die Kompositionswurzel (Atlas.IDE.Base.Shell.Composition.PluginSettings), gespeichert wird in
/// Atlas.IDE.Base.Core.Settings.</remarks>
unit Atlas.IDE.Base.Adapters.SettingsLock;

interface

uses
  System.SysUtils;

type
  /// <summary>Führt Arbeit aus, die immer nur eine IDE zugleich tut.</summary>
  TAtlasSettingsMutex = class
  public const
    /// <summary>Name der Sperre für die Einstellungen; gilt je Anmeldung bei Windows wie die Registry des
    /// Benutzers.</summary>
    cName = 'Local\Atlas.IDE.Settings';
    /// <summary>So lange wartet das Speichern im Hauptthread höchstens auf eine andere IDE.</summary>
    cPatienceMs = 2000;
  public
    /// <summary>Führt AWork aus, solange dieser Thread die Sperre AName hält. Nach APatienceMs oder ohne Sperre läuft
    /// AWork trotzdem: Eine hängende IDE darf die andere nicht am Speichern hindern.</summary>
    class procedure Run(const AName: string; APatienceMs: Cardinal; const AWork: TProc); static;
  end;

implementation

uses
  Winapi.Windows;

{ TAtlasSettingsMutex }

class procedure TAtlasSettingsMutex.Run(const AName: string; APatienceMs: Cardinal; const AWork: TProc);
var
  mMutex: THandle;
  mWait: Cardinal;
  mOwned: Boolean;
begin
  mMutex := CreateMutex(nil, False, PChar(AName));
  mWait := WAIT_FAILED;
  if mMutex <> 0 then
  begin
    mWait := WaitForSingleObject(mMutex, APatienceMs);
  end;
  // WAIT_ABANDONED: Die andere IDE ist mitten im Speichern beendet worden, die Sperre gehört jetzt uns.
  mOwned := (mWait = WAIT_OBJECT_0) or (mWait = WAIT_ABANDONED);
  try
    AWork();
  finally
    if mOwned then
    begin
      ReleaseMutex(mMutex);
    end;
    if mMutex <> 0 then
    begin
      CloseHandle(mMutex);
    end;
  end;
end;

end.
