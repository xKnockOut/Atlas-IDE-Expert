/// <summary>Texte zur Herkunft eingereihter Methoden: Überschrift, Zeilen des Stapels und Statusleiste.</summary>
/// <remarks>
/// Texte zur Herkunft eingereihter Methoden (#859): Überschrift „Eingereiht mit TThread.Queue von Thread 4120“, Zeilen
/// des damaligen Stapels (Bibliothek zusammengefasst zu „5 Rahmen der Bibliothek“) und die Zeile der Statusleiste.
/// </remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.AsyncOriginView;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Contract.AsyncOrigin,
  Atlas.IDE.Debugger.Debug.Hosting.Logic;

type
  TAtlasAsyncOriginTexts = class
  private
    /// <summary>ACount Rahmen der Bibliothek als eine Zeile anhängen (ohne, wenn 0); ACount danach 0.</summary>
    class procedure AddLibrary(var ARows: TArray<string>; var AFrameIndex: TArray<Integer>; var ACount: Integer);
      static;
  public
    /// <summary>Überschrift der Liste zum Eintrag AEntry der Art AKind, mit Thread-Nummer.</summary>
    class function Title(ADebug: TAtlasDebugLogic; const AEntry: TAtlasAsyncEntry; AKind: TAtlasAsyncKind): string;
      static;
    /// <summary>„TForm1.Button1Click (Unit1.pas:30)“; ohne Quelltext nur die Routine.</summary>
    class function FrameText(ADebug: TAtlasDebugLogic; const AFrame: TAtlasDebugFrame): string; static;
    /// <summary>Zeilen des Stapels, oberster Rahmen zuerst: eigener Code je Zeile, Rahmen der Bibliothek dazwischen
    /// in einer Zeile. AFrameIndex nennt je Zeile den Rahmen (-1 für die zusammengefassten).</summary>
    class function Rows(ADebug: TAtlasDebugLogic; const AFrames: TAtlasDebugFrames;
      out AFrameIndex: TArray<Integer>): TArray<string>; static;
    /// <summary>Hinweis, dass zur Art AKind keine Herkunft gemerkt ist.</summary>
    class function NoneText(ADebug: TAtlasDebugLogic; AKind: TAtlasAsyncKind): string; static;
    /// <summary>Text der Statusleiste mit der Anzahl ASites der Aufrufstellen.</summary>
    class function StatusText(ASites: Integer): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Hosting.ThreadsTexts,
  Atlas.IDE.Debugger.Debug.Hosting.DeadlocksView;

{ TAtlasAsyncOriginTexts }

class procedure TAtlasAsyncOriginTexts.AddLibrary(var ARows: TArray<string>; var AFrameIndex: TArray<Integer>;
  var ACount: Integer);
begin
  if ACount > 0 then
  begin
    ARows := ARows + [TAtlasThreadsStrings.Fmt(TAtlasThreadsTextId.AsyncOriginLibrary, [ACount])];
    AFrameIndex := AFrameIndex + [-1];
  end;
  ACount := 0;
end;

class function TAtlasAsyncOriginTexts.Title(ADebug: TAtlasDebugLogic; const AEntry: TAtlasAsyncEntry;
  AKind: TAtlasAsyncKind): string;
begin
  Result := TAtlasThreadsStrings.Fmt(TAtlasThreadsTextId.AsyncOriginTitle,
    [ADebug.StopLogic.AsyncOrigin.KindName(AKind), AEntry.ThreadId]);
end;

class function TAtlasAsyncOriginTexts.FrameText(ADebug: TAtlasDebugLogic; const AFrame: TAtlasDebugFrame): string;
begin
  Result := TAtlasDebugWaitTexts.ShortRoutine(ADebug.CallStackLogic.RoutineOf(AFrame.Header));
  if AFrame.HasSource then
  begin
    Result := TAtlasThreadsStrings.Fmt(TAtlasThreadsTextId.AsyncOriginFrame,
      [Result, ExtractFileName(AFrame.FileName), AFrame.Line]);
  end;
end;

class function TAtlasAsyncOriginTexts.Rows(ADebug: TAtlasDebugLogic; const AFrames: TAtlasDebugFrames;
  out AFrameIndex: TArray<Integer>): TArray<string>;
var
  mIndex, mLibrary: Integer;
begin
  Result := nil;
  AFrameIndex := nil;
  mLibrary := 0;
  for mIndex := 0 to High(AFrames) do
  begin
    if not AFrames[mIndex].Own then
    begin
      Inc(mLibrary);
      Continue;
    end;
    // Die Rahmen der Bibliothek davor als eine Zeile.
    AddLibrary(Result, AFrameIndex, mLibrary);
    Result := Result + [FrameText(ADebug, AFrames[mIndex])];
    AFrameIndex := AFrameIndex + [mIndex];
  end;
  AddLibrary(Result, AFrameIndex, mLibrary);
end;

class function TAtlasAsyncOriginTexts.NoneText(ADebug: TAtlasDebugLogic; AKind: TAtlasAsyncKind): string;
begin
  Result := TAtlasThreadsStrings.Fmt(TAtlasThreadsTextId.AsyncOriginNone,
    [ADebug.StopLogic.AsyncOrigin.KindName(AKind)]);
end;

class function TAtlasAsyncOriginTexts.StatusText(ASites: Integer): string;
begin
  Result := TAtlasThreadsStrings.Fmt(TAtlasThreadsTextId.AsyncOriginStatus, [ASites]);
end;

end.
