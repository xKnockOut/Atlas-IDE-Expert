/// <summary>Adapter: meldet das Ende der Testläufe aus dem Modul Tests an die Checkliste im Fenster „Atlas-Issue“.
/// </summary>
/// <remarks>
/// Tests zu den Punkten der Checkliste (#2644), Rolle Adapters: TAtlasIssueTestsListener erfüllt IAtlasTestsListener
/// aus Atlas.IDE.Base.Foundation.Tests und ruft den Hörer des Trackers. Anlegen und Anmelden nur in der Komposition
/// des Moduls. Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Adapters.IssueTests;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Tests;

type
  /// <summary>Ruft AFinished am Ende jedes Testlaufs.</summary>
  TAtlasIssueTestsListener = class(TInterfacedObject, IAtlasTestsListener)
  private
    FFinished: TProc;
  public
    /// <summary>Hörer, der AFinished ruft; nil = nichts.</summary>
    constructor Create(const AFinished: TProc);
    /// <inheritdoc/>
    procedure TestsFinished(const ATestProject: string; APassed, AFailed: Integer);
  end;

implementation

uses
  Atlas.Plugin.Calls.Optional;

{ TAtlasIssueTestsListener }

constructor TAtlasIssueTestsListener.Create(const AFinished: TProc);
begin
  inherited Create;
  FFinished := AFinished;
end;

procedure TAtlasIssueTestsListener.TestsFinished(const ATestProject: string; APassed, AFailed: Integer);
begin
  // Die Summen spielen keine Rolle: Den Stand je Test liefert IAtlasTestCatalog.
  TAtlasCalls.Call(FFinished);
end;

end.
