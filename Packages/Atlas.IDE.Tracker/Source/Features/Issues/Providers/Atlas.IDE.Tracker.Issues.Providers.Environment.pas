/// <summary>Setzt Fenster, Dateizugriff und Shell des Moduls hinter IAtlasTrackerEnvironment.</summary>
/// <remarks>
/// Ohne eigenen Zustand: Alle Exemplare setzen dieselbe Umgebung (TAtlasTrackerFiles, TAtlasTrackerViews).</remarks>
unit Atlas.IDE.Tracker.Issues.Providers.Environment;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Contract.Files;

type
  /// <summary>Umgebung des Moduls Tracker.</summary>
  TAtlasTrackerEnvironment = class(TInterfacedObject, IAtlasTrackerEnvironment)
  public
    /// <inheritdoc/>
    procedure Install(const AFiles: IAtlasTrackerFiles; const AShell: IAtlasTrackerShell);
    /// <inheritdoc/>
    procedure Uninstall;
    /// <inheritdoc/>
    procedure UseWindows(const AWindows: TAtlasTrackerWindows);
    /// <inheritdoc/>
    function Files: IAtlasTrackerFiles;
    /// <inheritdoc/>
    function OpenPage(const AUrl: string): Boolean;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.Files,
  Atlas.IDE.Tracker.Issues.Internals.Views;

{ TAtlasTrackerEnvironment }

procedure TAtlasTrackerEnvironment.Install(const AFiles: IAtlasTrackerFiles; const AShell: IAtlasTrackerShell);
begin
  TAtlasTrackerFiles.Install(AFiles, AShell);
end;

procedure TAtlasTrackerEnvironment.Uninstall;
begin
  TAtlasTrackerFiles.Uninstall;
end;

procedure TAtlasTrackerEnvironment.UseWindows(const AWindows: TAtlasTrackerWindows);
begin
  TAtlasTrackerViews.Use(AWindows);
end;

function TAtlasTrackerEnvironment.Files: IAtlasTrackerFiles;
begin
  Result := TAtlasTrackerFiles.Files;
end;

function TAtlasTrackerEnvironment.OpenPage(const AUrl: string): Boolean;
begin
  Result := TAtlasTrackerFiles.Shell.Open(AUrl);
end;

end.
