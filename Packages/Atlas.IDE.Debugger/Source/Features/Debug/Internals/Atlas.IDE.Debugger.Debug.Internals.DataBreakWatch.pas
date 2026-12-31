/// <summary>Ablauf von „Anhalten bei Datenzugriff“ ohne IDE: neuer Halt, Auswertung an der Haltestelle und
/// Entscheidung.</summary>
/// <remarks>
/// Ablauf von „Anhalten bei Datenzugriff“ (#870) ohne IDE, prüfbar: ob ein Halt
/// neu ist, was Atlas an einer Haltestelle auswertet und wie es entscheidet.
/// Atlas.IDE.Debugger.Debug.Hosting.DataBreak fragt Debugger und Server.
/// - Neuer Halt: Das Programm lief seit dem letzten Weiterlaufen, steht an
///   einer anderen Stelle, oder steht nach dem Weiterlaufen noch eine Weile an
///   derselben (dieselbe Zeile in einer Schleife, ohne dass der Takt das Laufen
///   gesehen hat). Wo Atlas angehalten hat oder der Benutzer steht, ist nie neu,
///   bis das Programm wieder läuft.
/// - Weiterlaufen: Endete ein Schritt des Benutzers an der Haltestelle oder steht
///   dort ein Haltepunkt, der nicht von dieser Funktion ist, bleibt das Programm
///   auch ohne Treffer stehen (#4571).
/// - Auswertung: Text (SQL bzw. URL) als Zeichenkette, HTTP-Methode aus dem
///   Namen des Aufrufs oder dem Ausdruck der Klasse, SQL-Parameter als
///   „Name=Wert“. Was sich nicht auswerten lässt, zählt als Treffer.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.DataBreakWatch;

interface

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract.DataBreak;

type
  TAtlasDataWatch = record
    Active: Boolean;
    /// <summary>Lief das Programm seit dem letzten Weiterlaufen bzw. Halt?</summary>
    SeenRunning: Boolean;
    /// <summary>Steht das Programm an LastFile/LastLine, weil Atlas oder der Benutzer es dort hält?</summary>
    Holding: Boolean;
    LastFile: string;
    LastLine: Integer;
    ResumedAt: UInt64;
    /// <summary>Ist ein Schritt des Benutzers unterwegs, und seit wann?</summary>
    Stepping: Boolean;
    SteppedAt: UInt64;
    /// <summary>Endete am letzten neuen Halt ein Schritt des Benutzers?</summary>
    AfterStep: Boolean;
    /// <summary>Beobachtung beginnt; das Programm steht nicht oder an AFileName/ALine (ALine -1: läuft).</summary>
    procedure Start(const AFileName: string; ALine: Integer);
    /// <summary>Atlas lässt das Programm an AFileName/ALine zur Zeit ANow weiterlaufen.</summary>
    procedure Resumed(const AFileName: string; ALine: Integer; ANow: UInt64);
    /// <summary>Programm steht an AFileName/ALine und bleibt dort, bis es wieder läuft.</summary>
    procedure Held(const AFileName: string; ALine: Integer);
    /// <summary>Das Programm läuft wieder: der nächste Halt ist neu, ein Festhalten endet.</summary>
    procedure Running;
    /// <summary>Der Benutzer löst zur Zeit ANow einen Schritt aus; der nächste neue Halt gehört dazu.</summary>
    procedure Stepped(ANow: UInt64);
    /// <summary>Ist der Halt in AFileName an ALine neu (seit dem letzten Lauf oder an anderer Stelle)? Ein neuer Halt
    /// beendet den Schritt; endet er an derselben Stelle, gilt er nach cSameStopMs als beendet.</summary>
    function StoppedAnew(const AFileName: string; ALine: Integer; ANow: UInt64): Boolean;
    /// <summary>Darf Atlas am neuen Halt weiterlaufen lassen: kein Schritt endete dort, kein fremder Haltepunkt
    /// (AUserBreakpoint)?</summary>
    function MayResume(AUserBreakpoint: Boolean): Boolean;
  end;

  TAtlasDataBreakWatch = class
  public const
    /// <summary>Steht das Programm so lange nach dem Weiterlaufen an derselben Stelle, hielt es dort erneut.
    /// </summary>
    cSameStopMs = 500;
  private
    /// <summary>Wertet AExpression aus und liest den Wert als Zeichenkette; False ohne Ausdruck oder wenn das nicht
    /// geht.</summary>
    class function Text(const AExpression: string; const AEvaluate: TAtlasDataEvaluate; out AText: string): Boolean;
      static;
    /// <summary>HTTP-Verb des Aufrufs an ASite: ausgewertet, sonst aus der Stelle selbst.</summary>
    class function HttpMethod(const ASite: TAtlasDataSite; const AClass: TAtlasDataClass;
      const AEvaluate: TAtlasDataEvaluate): string; static;
    /// <summary>Parameter des Aufrufs an ASite als Name=Wert; leer, wenn ihre Zahl nicht auszuwerten ist.</summary>
    class function Params(const ASite: TAtlasDataSite; const AClass: TAtlasDataClass;
      const AEvaluate: TAtlasDataEvaluate): TArray<string>; static;
  public
    /// <summary>Text, HTTP-Methode und Parameter der Stelle ASite im angehaltenen Programm.</summary>
    class function Values(const ASite: TAtlasDataSite; const AClass: TAtlasDataClass;
      const AEvaluate: TAtlasDataEvaluate): TAtlasDataValues; static;
    /// <summary>Entscheidung an der Haltestelle ALocation: die erste Stelle, die anhält oder protokolliert; sonst
    /// still weiter.</summary>
    class function Judge(const AChoice: TAtlasDataChoice; const ASites: TArray<TAtlasDataSite>;
      const AClasses: TArray<TAtlasDataClass>; const ALocation: TAtlasDataLocation;
      const AEvaluate: TAtlasDataEvaluate): TAtlasDataVerdict; static;
  end;

  /// <summary>Beobachtung als IAtlasDataWatch für das Hosting (#3093).</summary>
  TAtlasDataWatcher = class(TInterfacedObject, IAtlasDataWatch)
  private
    FWatch: TAtlasDataWatch;
  public
    /// <inheritdoc/>
    function Active: Boolean;
    /// <inheritdoc/>
    function LastFile: string;
    /// <inheritdoc/>
    function LastLine: Integer;
    /// <inheritdoc/>
    procedure Start(const AFileName: string; ALine: Integer);
    /// <inheritdoc/>
    procedure Resumed(const AFileName: string; ALine: Integer; ANow: UInt64);
    /// <inheritdoc/>
    procedure Held(const AFileName: string; ALine: Integer);
    /// <inheritdoc/>
    procedure Running;
    /// <inheritdoc/>
    procedure Stepped(ANow: UInt64);
    /// <inheritdoc/>
    function StoppedAnew(const AFileName: string; ALine: Integer; ANow: UInt64): Boolean;
    /// <inheritdoc/>
    function MayResume(AUserBreakpoint: Boolean): Boolean;
  end;

implementation

uses
  System.Math,
  Atlas.Text.PathKeys,
  Atlas.IDE.Debugger.Debug.Internals.DataBreakPatterns,
  Atlas.IDE.Debugger.Debug.Internals.DataBreak;

{ TAtlasDataWatch }

procedure TAtlasDataWatch.Start(const AFileName: string; ALine: Integer);
begin
  Active := True;
  ResumedAt := 0;
  Stepping := False;
  AfterStep := False;
  if ALine < 0 then
  begin
    LastFile := '';
    LastLine := -1;
    Holding := False;
    SeenRunning := True;
  end
  else
  begin
    Held(AFileName, ALine);
  end;
end;

procedure TAtlasDataWatch.Resumed(const AFileName: string; ALine: Integer; ANow: UInt64);
begin
  LastFile := AFileName;
  LastLine := ALine;
  ResumedAt := ANow;
  Holding := False;
  SeenRunning := False;
end;

procedure TAtlasDataWatch.Held(const AFileName: string; ALine: Integer);
begin
  LastFile := AFileName;
  LastLine := ALine;
  Holding := True;
  SeenRunning := False;
end;

procedure TAtlasDataWatch.Running;
begin
  SeenRunning := True;
  Holding := False;
end;

procedure TAtlasDataWatch.Stepped(ANow: UInt64);
begin
  Stepping := True;
  SteppedAt := ANow;
end;

function TAtlasDataWatch.StoppedAnew(const AFileName: string; ALine: Integer; ANow: UInt64): Boolean;
begin
  if SeenRunning or (ALine <> LastLine) or not TPathKeys.Same(AFileName, LastFile) then
  begin
    Result := True;
  end
  else if Holding then
  begin
    Result := False;
  end
  else
  begin
    Result := ANow >= ResumedAt + TAtlasDataBreakWatch.cSameStopMs;
  end;
  if Result then
  begin
    AfterStep := Stepping;
    Stepping := False;
  end
  else if Stepping and (ANow >= SteppedAt + TAtlasDataBreakWatch.cSameStopMs) then
  begin
    // Schritt innerhalb derselben Zeile: Der nächste Halt gehört nicht mehr dazu.
    Stepping := False;
  end;
end;

function TAtlasDataWatch.MayResume(AUserBreakpoint: Boolean): Boolean;
begin
  Result := not AfterStep and not AUserBreakpoint;
end;

{ TAtlasDataBreakWatch }

class function TAtlasDataBreakWatch.Text(const AExpression: string; const AEvaluate: TAtlasDataEvaluate;
  out AText: string): Boolean;
var
  mValue: string;
begin
  AText := '';
  Result := (AExpression <> '') and AEvaluate(AExpression, mValue) and
    TAtlasDataPatterns.DebuggerString(mValue, AText);
end;

class function TAtlasDataBreakWatch.HttpMethod(const ASite: TAtlasDataSite; const AClass: TAtlasDataClass;
  const AEvaluate: TAtlasDataEvaluate): string;
var
  mExpression, mValue: string;
begin
  mExpression := TAtlasDataBreak.MethodExpression(ASite, AClass);
  if mExpression = '' then
  begin
    Exit(TAtlasDataPatterns.HttpMethodOf(ASite.Method));
  end;
  Result := '';
  if AEvaluate(mExpression, mValue) then
  begin
    Result := TAtlasDataPatterns.HttpMethodOf(mValue);
  end;
end;

class function TAtlasDataBreakWatch.Params(const ASite: TAtlasDataSite; const AClass: TAtlasDataClass;
  const AEvaluate: TAtlasDataEvaluate): TArray<string>;
var
  mExpression, mValue, mName: string;
  mCount, mIndex: Integer;
begin
  Result := nil;
  mExpression := TAtlasDataBreak.ParamCountExpression(ASite, AClass);
  if (mExpression = '') or not AEvaluate(mExpression, mValue) or not TryStrToInt(Trim(mValue), mCount) then
  begin
    Exit;
  end;
  for mIndex := 0 to Min(mCount, TAtlasDataBreak.cMaxParams) - 1 do
  begin
    if not Text(TAtlasDataBreak.ParamNameExpression(ASite, AClass, mIndex), AEvaluate, mName) or
      not AEvaluate(TAtlasDataBreak.ParamValueExpression(ASite, AClass, mIndex), mValue) then
    begin
      Exit;
    end;
    Result := Result + [mName + '=' + Trim(mValue)];
  end;
end;

class function TAtlasDataBreakWatch.Values(const ASite: TAtlasDataSite; const AClass: TAtlasDataClass;
  const AEvaluate: TAtlasDataEvaluate): TAtlasDataValues;
begin
  Result := Default(TAtlasDataValues);
  Result.Evaluated := Text(TAtlasDataBreak.TextExpression(ASite, AClass), AEvaluate, Result.Text);
  if not Result.Evaluated then
  begin
    Exit;
  end;
  if ASite.Kind = TAtlasDataKind.Http then
  begin
    Result.HttpMethod := HttpMethod(ASite, AClass, AEvaluate);
    // Ohne Methode lässt sich ein Muster mit Methoden nicht prüfen: lieber anhalten.
    Result.Evaluated := Result.HttpMethod <> '';
  end
  else
  begin
    Result.Params := Params(ASite, AClass, AEvaluate);
  end;
end;

class function TAtlasDataBreakWatch.Judge(const AChoice: TAtlasDataChoice; const ASites: TArray<TAtlasDataSite>;
  const AClasses: TArray<TAtlasDataClass>; const ALocation: TAtlasDataLocation;
  const AEvaluate: TAtlasDataEvaluate): TAtlasDataVerdict;
var
  mItem: Integer;
  mClass: TAtlasDataClass;
  mValues: TAtlasDataValues;
  mOutcome: TAtlasDataOutcome;
begin
  Result := Default(TAtlasDataVerdict);
  Result.Outcome := TAtlasDataOutcome.Continue;
  Result.Site := -1;
  for mItem in ALocation.Items do
  begin
    if not (ASites[mItem].Kind in AChoice.Kinds) then
    begin
      Continue;
    end;
    mValues := Default(TAtlasDataValues);
    if TAtlasDataBreak.ClassOf(AClasses, ASites[mItem].WatchedClass, mClass) then
    begin
      mValues := Values(ASites[mItem], mClass, AEvaluate);
    end;
    mOutcome := TAtlasDataBreak.Decide(AChoice, ASites[mItem], mValues);
    if mOutcome <> TAtlasDataOutcome.Continue then
    begin
      Result.Outcome := mOutcome;
      Result.Site := mItem;
      Result.Values := mValues;
      Exit;
    end;
  end;
end;

{ TAtlasDataWatcher }

function TAtlasDataWatcher.Active: Boolean;
begin
  Result := FWatch.Active;
end;

function TAtlasDataWatcher.LastFile: string;
begin
  Result := FWatch.LastFile;
end;

function TAtlasDataWatcher.LastLine: Integer;
begin
  Result := FWatch.LastLine;
end;

procedure TAtlasDataWatcher.Start(const AFileName: string; ALine: Integer);
begin
  FWatch.Start(AFileName, ALine);
end;

procedure TAtlasDataWatcher.Resumed(const AFileName: string; ALine: Integer; ANow: UInt64);
begin
  FWatch.Resumed(AFileName, ALine, ANow);
end;

procedure TAtlasDataWatcher.Held(const AFileName: string; ALine: Integer);
begin
  FWatch.Held(AFileName, ALine);
end;

procedure TAtlasDataWatcher.Running;
begin
  FWatch.Running;
end;

procedure TAtlasDataWatcher.Stepped(ANow: UInt64);
begin
  FWatch.Stepped(ANow);
end;

function TAtlasDataWatcher.MayResume(AUserBreakpoint: Boolean): Boolean;
begin
  Result := FWatch.MayResume(AUserBreakpoint);
end;

function TAtlasDataWatcher.StoppedAnew(const AFileName: string; ALine: Integer; ANow: UInt64): Boolean;
begin
  Result := FWatch.StoppedAnew(AFileName, ALine, ANow);
end;

end.
