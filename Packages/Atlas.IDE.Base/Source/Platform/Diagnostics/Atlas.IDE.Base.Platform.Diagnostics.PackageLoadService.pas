/// <summary>Ladezeit je Package: hält die Messung beim Start der IDE zusammen.</summary>
/// <remarks>
/// Ladezeit je Package (#516): hält die Messung beim Start der IDE zusammen. Start meldet die Benachrichtigung an
/// (nur mit diagnostics.packageLoadTimes), Finish wertet nach der freien Nachrichtenschleife aus, schreibt die Werte
/// der letzten fünf Starts in package-loads.txt neben die übrigen Daten von Atlas und meldet wieder ab; Latest liefert,
/// was das Fenster „Ladezeit der Packages“ zeigt. Die Datei enthält nur Dateinamen und Millisekunden; ist sie nicht zu
/// schreiben, fehlt der Vergleich beim nächsten Start, sonst nichts.</remarks>
unit Atlas.IDE.Base.Platform.Diagnostics.PackageLoadService;

interface

uses
  System.SysUtils,
  Atlas.Text.TestSeam,
  Atlas.Plugin.Diagnostics.PackageLoads;

type
  TAtlasPackageLoadService = class
  public const
    cFileName = 'package-loads.txt';
  public
    /// <summary>Ordner der Daten von Atlas (%LOCALAPPDATA%\Atlas).</summary>
    class function DefaultFolder: string; static;
    /// <summary>Anmelden, wenn AEnabled; sonst bleibt Latest leer.</summary>
    class procedure Start(AEnabled: Boolean); static;
    /// <summary>Auswerten zum Zeitpunkt AEndMs (TAtlasWatchdog.Timestamp) und abmelden; die früheren Starts stehen
    /// in DefaultFolder.</summary>
    class procedure Finish(AEndMs: Int64); overload; static;
    /// <summary>Wie Finish, die Datei mit den früheren Starts liegt aber in AFolder (Tests).</summary>
    [TestSeam]
    class procedure Finish(AEndMs: Int64; const AFolder: string); overload; static;
    /// <summary>Abmelden, ohne auszuwerten (vor dem Entladen).</summary>
    class procedure Stop; static;
    /// <summary>Werte des letzten Starts; ohne Messung leer.</summary>
    class function Latest: TAtlasPackageLoadResult; static;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Plugin.Files.Contract,
  Atlas.Plugin.Files.DataFile,
  Atlas.IDE.Base.Platform.Diagnostics.PackageLoadWatch,
  Atlas.Text.AppData;

var
  GLatest: TAtlasPackageLoadResult;

{ TAtlasPackageLoadService }

class function TAtlasPackageLoadService.DefaultFolder: string;
begin
  Result := TPath.Combine(TAppData.Local, 'Atlas');
end;

class procedure TAtlasPackageLoadService.Start(AEnabled: Boolean);
begin
  GLatest := Default(TAtlasPackageLoadResult);
  if AEnabled then
  begin
    TAtlasPackageLoadWatch.Start;
  end;
end;

class procedure TAtlasPackageLoadService.Finish(AEndMs: Int64);
begin
  Finish(AEndMs, DefaultFolder);
end;

class procedure TAtlasPackageLoadService.Finish(AEndMs: Int64; const AFolder: string);
var
  mFile, mText: string;
  mHistory: TAtlasPackageLoadHistory;
begin
  if not TAtlasPackageLoadWatch.Active then
  begin
    Exit;
  end;
  TAtlasPackageLoadWatch.Stop;
  mFile := TPath.Combine(AFolder, cFileName);
  mHistory := Default(TAtlasPackageLoadHistory);
  if TAtlasDataFile.TryRead(mFile, mText) then
  begin
    mHistory := TAtlasPackageLoadHistory.Parse(mText);
  end;
  GLatest := TAtlasPackageLoads.Build(TAtlasPackageLoadWatch.Events, AEndMs, TAtlasPackageLoadWatch.Earlier,
    TAtlasPackageLoadWatch.BeforeMs, mHistory);
  mHistory.Add(GLatest.Rows);
  try
    TAtlasDataFile.Write(mFile, mHistory.Text);
  except
    on E: Exception do
    begin
      // Ohne Datei fehlt nur der Vergleich beim nächsten Start; andere Fehler gehen weiter.
      if not ((E is EInOutError) or (E is EOSError) or (E is EAtlasTextFileError)) then
      begin
        raise;
      end;
      TAtlasDataFile.ReportNotWritten(cFileName, E);
    end;
  end;
end;

class procedure TAtlasPackageLoadService.Stop;
begin
  TAtlasPackageLoadWatch.Stop;
end;

class function TAtlasPackageLoadService.Latest: TAtlasPackageLoadResult;
begin
  Result := GLatest;
end;

end.
