/// <summary>Statusseite des Prozesses (#1902) mit den Sockets der Plattform und den Statusdateien.</summary>
/// <remarks>
/// Host-Rolle Shell: Komposition der Statusseite (Core.StatusPage). Je Prozess gibt es eine Seite, weil alle Server
/// dieselben Statusdateien zeigen.</remarks>
unit Shell.Composition.StatusPage;

interface

uses
  Core.StatusPage;

type
  /// <summary>Hält die Statusseite des Prozesses.</summary>
  TShellStatusPage = class
  private
    class var FShared: TCoreStatusPage;
  public
    /// <summary>Seite des Prozesses über die Statusdateien unter dem Index-Cache und die Sockets der Plattform.
    /// </summary>
    class function Shared: TCoreStatusPage; static;
    /// <summary>Gibt die Seite des Prozesses frei (Ende von TApplicationShell.Run).</summary>
    class procedure ReleaseShared; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Diagnostics.StatusFile,
  Atlas.Common.Index.CacheDirectory,
  Shell.Composition.Platform;

{ TShellStatusPage }

class function TShellStatusPage.Shared: TCoreStatusPage;
begin
  if FShared = nil then
  begin
    FShared := TCoreStatusPage.Create(TShellPlatformAdapters.HttpListeners(),
      function: TArray<TServerStatusEntry>
      begin
        Result := TServerStatusFile.List(TIndexCacheDirectory.DefaultRoot, Now, nil);
      end);
  end;
  Result := FShared;
end;

class procedure TShellStatusPage.ReleaseShared;
begin
  FreeAndNil(FShared);
end;

initialization

finalization
  // Absicherung für Prozesse ohne TApplicationShell.Run (Tests mit der Komposition).
  TShellStatusPage.ReleaseShared;

end.
