/// <summary>Vertrag des Bau-Zwillings: die Arbeit im Hintergrund, Kopie des Arbeitsstands und Tests.</summary>
unit Atlas.IDE.Build.Twin.Contract.Jobs;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Framework.MatrixRows.Contract,
  Atlas.IDE.Build.Twin.Contract.Run,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Build.Twin.Contract;

type
  /// <summary>AWork im Hintergrund, danach ADone im Hauptthread, auch wenn die Sicherung die Funktion inzwischen
  /// abgeschaltet hat: Der Ablauf wartet darauf. False, wenn nichts gestartet wurde.</summary>
  TAtlasTwinBackground = reference to function(const AWork, ADone: TProc): Boolean;

  /// <summary>Öffnet die Arbeitskopie des Ordners AFolder; ihre Aufrufe von git bzw. svn enden mit ACancelled.
  /// </summary>
  TAtlasTwinOpenCopy = reference to function(const AFolder: string;
    const ACancelled: TFunc<Boolean>): IAtlasVersionControl;

  /// <summary>Neuer Prozessläufer, dessen Prozesse mit ACancelled enden.</summary>
  TAtlasTwinNewRunner = reference to function(const ACancelled: TFunc<Boolean>): IAtlasVcsRunner;

  /// <summary>Was nur die IDE über ungespeicherte Dateien weiß. Nur im Hauptthread.</summary>
  IAtlasTwinBuffers = interface
    ['{94F2B06E-D7A1-4C3B-8E59-6A0C1F72D8B5}']
    /// <summary>Ungespeicherte Texte aller offenen Dateien in der Kodierung ihrer Datei.</summary>
    function Unsaved: TArray<TAtlasTwinBuffer>;
    /// <summary>Projekte und Gruppe mit ungespeicherten Änderungen: Ihre Dateien nimmt die Kopie von der
    /// Platte.</summary>
    function UnsavedProjects: TArray<string>;
  end;

  /// <summary>Was die Arbeit im Hintergrund von außen braucht.</summary>
  TAtlasTwinJobsHost = record
    /// <summary>Einstellung build.twin.snapshot: Vor dem Bau eine Kopie anlegen?</summary>
    Snapshot: TFunc<Boolean>;
    /// <summary>Ordner, unter dem die Kopien liegen.</summary>
    CopiesFolder: string;
    /// <summary>Ungespeicherte Dateien der IDE.</summary>
    Buffers: IAtlasTwinBuffers;
    /// <summary>Startet Arbeit im Hintergrund.</summary>
    Background: TAtlasTwinBackground;
    /// <summary>Öffnet eine Arbeitskopie (im Hintergrund aufgerufen).</summary>
    OpenCopy: TAtlasTwinOpenCopy;
    /// <summary>Prozessläufer für die Testprogramme; er verwirft ihre Ausgabe, statt sie bei zu viel davon zu
    /// beenden.</summary>
    NewRunner: TAtlasTwinNewRunner;
    /// <summary>Zeile in das Meldungsfenster.</summary>
    Message: TProc<string>;
  end;

  /// <summary>Kopie des Arbeitsstands vor dem Bau und Tests danach; es läuft immer nur eins davon. Mit der letzten
  /// Referenz endet laufende Arbeit. Nur im Hauptthread.</summary>
  IAtlasTwinJobs = interface
    ['{C7E05D19-28B4-4A6F-B3D2-F91A4E8C6073}']
    /// <summary>Bereitet den Lauf für AProject vor und meldet das Ende immer über ADone, auch nach Cancel.</summary>
    procedure Prepare(const AProject: string; const ADone: TAtlasTwinPreparedProc);
    /// <summary>Führt das Testprogramm aus, das ABuilt gebaut hat, und meldet das Ende immer über ADone, auch nach
    /// Cancel.</summary>
    procedure RunTests(const ABuilt: TAtlasMatrixRow; const ADone: TAtlasTwinTested);
    /// <summary>Laufende Arbeit abbrechen; ihr Ergebnis kommt mit einem Fehler an.</summary>
    procedure Cancel;
  end;

implementation

end.
