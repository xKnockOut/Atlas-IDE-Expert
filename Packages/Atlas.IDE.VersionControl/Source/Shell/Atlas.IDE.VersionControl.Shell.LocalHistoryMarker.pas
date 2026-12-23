/// <summary>Marken des lokalen Verlaufs vor Befehlen von Git und SVN (#4005): hüllt den Prozessläufer ein und kennt den
/// Aufzeichner, solange der Verlauf läuft.</summary>
/// <remarks>
/// Eigene Unit, weil der Läufer für jeden Zugriff auf Git und SVN hier entsteht (Shell.FeatureServices), auch vor dem
/// Start des Verlaufs und nach seinem Ende; der Verlauf selbst (Shell.LocalHistory) braucht mit seinem Fenster wieder
/// die Dienste von dort. Den Aufzeichner setzt der Hauptthread, gelesen wird er im Thread des Befehls.</remarks>
unit Atlas.IDE.VersionControl.Shell.LocalHistoryMarker;

interface

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.LocalHistory.Recorder;

type
  /// <summary>Läufer mit Marke davor.</summary>
  TAtlasVcsShellLocalHistoryMarker = class
  public
    /// <summary>Ab jetzt setzt ARecorder die Marken; nil, wenn der Verlauf endet.</summary>
    class procedure Use(const ARecorder: IAtlasLocalHistoryRecorder); static;
    /// <summary>Läufer, der vor den ändernden Befehlen von ARunner eine Marke setzt, solange der Verlauf läuft. Darf
    /// vor Use entstehen.</summary>
    class function Marking(const ARunner: IAtlasVcsRunner): IAtlasVcsRunner; static;
  end;

implementation

uses
  System.SysUtils,
  System.SyncObjs,
  Atlas.Text.Locked,
  Atlas.IDE.VersionControl.LocalHistory.Adapters.MarkingRunner;

var
  /// <summary>Schützt GRecorder: Befehle laufen im Hintergrund.</summary>
  GLock: TCriticalSection;
  /// <summary>Aufzeichner für die Marken; nil, solange der Verlauf steht.</summary>
  GRecorder: IAtlasLocalHistoryRecorder;

/// <summary>Gleich läuft der Befehl ACommand („git pull“) im Ordner AFolder, im Thread des Befehls.</summary>
procedure BeforeCommand(ACommand, AFolder: string);
var
  mRecorder: IAtlasLocalHistoryRecorder;
begin
  mRecorder := TTextLocked.Read<IAtlasLocalHistoryRecorder>(GLock, GRecorder);
  if mRecorder <> nil then
  begin
    mRecorder.BeforeVcs(ACommand, AFolder);
  end;
end;

{ TAtlasVcsShellLocalHistoryMarker }

class procedure TAtlasVcsShellLocalHistoryMarker.Use(const ARecorder: IAtlasLocalHistoryRecorder);
begin
  GLock.Enter;
  try
    GRecorder := ARecorder;
  finally
    GLock.Leave;
  end;
end;

class function TAtlasVcsShellLocalHistoryMarker.Marking(const ARunner: IAtlasVcsRunner): IAtlasVcsRunner;
begin
  Result := TAtlasLocalHistoryMarkingRunner.Create(ARunner, BeforeCommand);
end;

initialization
  GLock := TCriticalSection.Create;

finalization
  FreeAndNil(GLock);

end.
