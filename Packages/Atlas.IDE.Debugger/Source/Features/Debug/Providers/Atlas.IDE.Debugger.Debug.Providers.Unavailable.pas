/// <summary>Logik von „kein Zugriff auf Wert“ für das Hosting, umgesetzt mit den Internals des Features
/// (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.Unavailable;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Unavailable,
  System.JSON,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits,
  Atlas.Plugin.Hover.Contract.DebugValue;

type
  /// <summary>Setzt IAtlasDebugUnavailableLogic um.</summary>
  TAtlasDebugUnavailableLogic = class(TInterfacedObject, IAtlasDebugUnavailableLogic)
  public
    /// <inheritdoc/>
    function ParsePatterns(const AText: string): TArray<string>;
    /// <inheritdoc/>
    function RootName(const AText: string): string;
    /// <inheritdoc/>
    function OptionOn(const AValue: string; ADefault: Boolean): Boolean;
    /// <inheritdoc/>
    function Explain(const AFacts: TAtlasUnavailableFacts): TAtlasUnavailableExplanation;
    /// <inheritdoc/>
    function PreviewLines(const AEdit: TLspWorkspaceEdit): TArray<string>;
    /// <inheritdoc/>
    procedure ReadServer(var AFacts: TAtlasUnavailableFacts; const AValue: TJSONValue);
    /// <inheritdoc/>
    function CanExplain(const AValue: TAtlasDebugValue; const APatterns: TArray<string>): Boolean;
    /// <inheritdoc/>
    function AskServer(AHasSession, AHasBuffer: Boolean; const AName: string): Boolean;
    /// <inheritdoc/>
    function OptionOf(ACause: TAtlasUnavailableCause): string;
    /// <inheritdoc/>
    function WithLifetime(ACause: TAtlasUnavailableCause): Boolean;
    /// <inheritdoc/>
    function OriginOf(const ASwitch: TAtlasUnavailableSwitch): TAtlasUnavailableOrigin;
    /// <inheritdoc/>
    function Joined(const AFirst, ASecond: string): string;
    /// <inheritdoc/>
    function FixOf(const AValue: TAtlasDebugValue; AIndex: Integer; out AFix: TAtlasUnavailableFix): Boolean;
    /// <inheritdoc/>
    function FixAllowed(const AExpression, ALastExpression: string; const AExplanation: TAtlasUnavailableExplanation;
      AFix: TAtlasUnavailableFix): Boolean;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.Unavailable,
  Atlas.IDE.Debugger.Debug.Internals.UnavailableNote;

{ TAtlasDebugUnavailableLogic }

function TAtlasDebugUnavailableLogic.ParsePatterns(const AText: string): TArray<string>;
begin
  Result := TAtlasDebugUnavailable.ParsePatterns(AText);
end;

function TAtlasDebugUnavailableLogic.RootName(const AText: string): string;
begin
  Result := TAtlasDebugUnavailable.RootName(AText);
end;

function TAtlasDebugUnavailableLogic.OptionOn(const AValue: string; ADefault: Boolean): Boolean;
begin
  Result := TAtlasDebugUnavailable.OptionOn(AValue, ADefault);
end;

function TAtlasDebugUnavailableLogic.Explain(const AFacts: TAtlasUnavailableFacts): TAtlasUnavailableExplanation;
begin
  Result := TAtlasDebugUnavailable.Explain(AFacts);
end;

function TAtlasDebugUnavailableLogic.PreviewLines(const AEdit: TLspWorkspaceEdit): TArray<string>;
begin
  Result := TAtlasDebugUnavailable.PreviewLines(AEdit);
end;

procedure TAtlasDebugUnavailableLogic.ReadServer(var AFacts: TAtlasUnavailableFacts; const AValue: TJSONValue);
begin
  TAtlasDebugUnavailable.ReadServer(AFacts, AValue);
end;

function TAtlasDebugUnavailableLogic.CanExplain(const AValue: TAtlasDebugValue;
  const APatterns: TArray<string>): Boolean;
begin
  Result := TAtlasUnavailableNote.CanExplain(AValue, APatterns);
end;

function TAtlasDebugUnavailableLogic.AskServer(AHasSession, AHasBuffer: Boolean; const AName: string): Boolean;
begin
  Result := TAtlasUnavailableNote.AskServer(AHasSession, AHasBuffer, AName);
end;

function TAtlasDebugUnavailableLogic.OptionOf(ACause: TAtlasUnavailableCause): string;
begin
  Result := TAtlasUnavailableNote.OptionOf(ACause);
end;

function TAtlasDebugUnavailableLogic.WithLifetime(ACause: TAtlasUnavailableCause): Boolean;
begin
  Result := TAtlasUnavailableNote.WithLifetime(ACause);
end;

function TAtlasDebugUnavailableLogic.OriginOf(const ASwitch: TAtlasUnavailableSwitch): TAtlasUnavailableOrigin;
begin
  Result := TAtlasUnavailableNote.OriginOf(ASwitch);
end;

function TAtlasDebugUnavailableLogic.Joined(const AFirst, ASecond: string): string;
begin
  Result := TAtlasUnavailableNote.Joined(AFirst, ASecond);
end;

function TAtlasDebugUnavailableLogic.FixOf(const AValue: TAtlasDebugValue; AIndex: Integer;
  out AFix: TAtlasUnavailableFix): Boolean;
begin
  Result := TAtlasUnavailableNote.FixOf(AValue, AIndex, AFix);
end;

function TAtlasDebugUnavailableLogic.FixAllowed(const AExpression, ALastExpression: string;
  const AExplanation: TAtlasUnavailableExplanation; AFix: TAtlasUnavailableFix): Boolean;
begin
  Result := TAtlasUnavailableNote.FixAllowed(AExpression, ALastExpression, AExplanation, AFix);
end;

end.
