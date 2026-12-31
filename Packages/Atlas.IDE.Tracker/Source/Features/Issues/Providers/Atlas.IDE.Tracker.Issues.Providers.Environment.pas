/// <summary>Umgebung des Moduls Tracker: Fenster, Dateizugriff und Shell in einem Objekt.</summary>
/// <remarks>
/// Die Komposition legt genau eine Umgebung an, setzt sie beim An- und Abmelden und reicht sie den Teilen über deren
/// Konstruktor. Die drei Zugänge bleiben dieselben Objekte; nach dem Lösen geschieht über sie nichts mehr.</remarks>
unit Atlas.IDE.Tracker.Issues.Providers.Environment;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Contract.Files,
  Atlas.IDE.Tracker.Issues.Internals.Files,
  Atlas.IDE.Tracker.Issues.Internals.Views;

type
  /// <summary>Umgebung des Moduls Tracker.</summary>
  TAtlasTrackerEnvironment = class(TInterfacedObject, IAtlasTrackerEnvironment, IAtlasTrackerSetup)
  strict private
    /// <summary>Dateizugriff; gehört FFilesRef.</summary>
    FFiles: TAtlasTrackerFiles;
    /// <summary>Hält FFiles.</summary>
    FFilesRef: IAtlasTrackerFiles;
    /// <summary>Shellzugriff; gehört FShellRef.</summary>
    FShell: TAtlasTrackerShell;
    /// <summary>Hält FShell.</summary>
    FShellRef: IAtlasTrackerShell;
    /// <summary>Fenster und Dienste; gehört FViewsRef.</summary>
    FViews: TAtlasTrackerViews;
    /// <summary>Hält FViews.</summary>
    FViewsRef: IAtlasTrackerViews;
  public
    /// <summary>Leere Umgebung: Nichts wird gelesen, geöffnet oder gezeigt, bis Install und UseWindows sie
    /// füllen.</summary>
    constructor Create;
    /// <inheritdoc/>
    procedure Install(const AFiles: IAtlasTrackerFiles; const AShell: IAtlasTrackerShell);
    /// <inheritdoc/>
    procedure Uninstall;
    /// <inheritdoc/>
    procedure UseWindows(const AWindows: TAtlasTrackerWindows);
    /// <inheritdoc/>
    function Files: IAtlasTrackerFiles;
    /// <inheritdoc/>
    function Shell: IAtlasTrackerShell;
    /// <inheritdoc/>
    function Views: IAtlasTrackerViews;
  end;

implementation

{ TAtlasTrackerEnvironment }

constructor TAtlasTrackerEnvironment.Create;
begin
  inherited Create;
  FFiles := TAtlasTrackerFiles.Create;
  FFilesRef := FFiles;
  FShell := TAtlasTrackerShell.Create;
  FShellRef := FShell;
  FViews := TAtlasTrackerViews.Create;
  FViewsRef := FViews;
end;

procedure TAtlasTrackerEnvironment.Install(const AFiles: IAtlasTrackerFiles; const AShell: IAtlasTrackerShell);
begin
  FFiles.Use(AFiles);
  FShell.Use(AShell);
end;

procedure TAtlasTrackerEnvironment.Uninstall;
begin
  Install(nil, nil);
end;

procedure TAtlasTrackerEnvironment.UseWindows(const AWindows: TAtlasTrackerWindows);
begin
  FViews.Use(AWindows);
end;

function TAtlasTrackerEnvironment.Files: IAtlasTrackerFiles;
begin
  Result := FFilesRef;
end;

function TAtlasTrackerEnvironment.Shell: IAtlasTrackerShell;
begin
  Result := FShellRef;
end;

function TAtlasTrackerEnvironment.Views: IAtlasTrackerViews;
begin
  Result := FViewsRef;
end;

end.
