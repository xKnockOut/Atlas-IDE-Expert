/// <summary>Logik von „kein Zugriff auf Wert“ für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik von „kein Zugriff auf Wert“ für das Hosting (#3093): füllt TAtlasDebugUnavailableLogic mit
/// TAtlasDebugUnavailable und TAtlasUnavailableNote (Root) und legt sie in TAtlasDebugUnavailableSlot ab.</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.Unavailable;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Unavailable;

/// <summary>Logik von „kein Zugriff auf Wert“ aus Root.</summary>
function UnavailableLogic: TAtlasDebugUnavailableLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseUnavailableLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseUnavailableLogic;

implementation

uses
  System.JSON,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits,
  Atlas.Plugin.Hover.Contract.DebugValue,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic,
  Atlas.IDE.Debugger.Debug.Internals.Unavailable,
  Atlas.IDE.Debugger.Debug.Internals.UnavailableNote;

/// <summary>Erkennen, Tatsachen und Erklärung.</summary>
procedure FillFacts(var ALogic: TAtlasDebugUnavailableLogic);
begin
  ALogic.ParsePatterns :=
    function(const AText: string): TArray<string>
    begin
      Result := TAtlasDebugUnavailable.ParsePatterns(AText);
    end;
  ALogic.RootName :=
    function(const AText: string): string
    begin
      Result := TAtlasDebugUnavailable.RootName(AText);
    end;
  ALogic.OptionOn :=
    function(const AValue: string; ADefault: Boolean): Boolean
    begin
      Result := TAtlasDebugUnavailable.OptionOn(AValue, ADefault);
    end;
  ALogic.Explain :=
    function(const AFacts: TAtlasUnavailableFacts): TAtlasUnavailableExplanation
    begin
      Result := TAtlasDebugUnavailable.Explain(AFacts);
    end;
  ALogic.PreviewLines :=
    function(const AEdit: TLspWorkspaceEdit): TArray<string>
    begin
      Result := TAtlasDebugUnavailable.PreviewLines(AEdit);
    end;
  ALogic.ReadServer :=
    procedure(var AFacts: TAtlasUnavailableFacts; const AValue: TJSONValue)
    begin
      TAtlasDebugUnavailable.ReadServer(AFacts, AValue);
    end;
end;

/// <summary>Hinweis: ob erklärt wird, Ursprung und Texte.</summary>
procedure FillNote(var ALogic: TAtlasDebugUnavailableLogic);
begin
  ALogic.CanExplain :=
    function(const AValue: TAtlasDebugValue; const APatterns: TArray<string>): Boolean
    begin
      Result := TAtlasUnavailableNote.CanExplain(AValue, APatterns);
    end;
  ALogic.AskServer :=
    function(AHasSession, AHasBuffer: Boolean; const AName: string): Boolean
    begin
      Result := TAtlasUnavailableNote.AskServer(AHasSession, AHasBuffer, AName);
    end;
  ALogic.OptionOf :=
    function(ACause: TAtlasUnavailableCause): string
    begin
      Result := TAtlasUnavailableNote.OptionOf(ACause);
    end;
  ALogic.WithLifetime :=
    function(ACause: TAtlasUnavailableCause): Boolean
    begin
      Result := TAtlasUnavailableNote.WithLifetime(ACause);
    end;
  ALogic.OriginOf :=
    function(const ASwitch: TAtlasUnavailableSwitch): TAtlasUnavailableOrigin
    begin
      Result := TAtlasUnavailableNote.OriginOf(ASwitch);
    end;
  ALogic.Joined :=
    function(const AFirst, ASecond: string): string
    begin
      Result := TAtlasUnavailableNote.Joined(AFirst, ASecond);
    end;
end;

/// <summary>Korrekturen zum Hinweis.</summary>
procedure FillFixes(var ALogic: TAtlasDebugUnavailableLogic);
begin
  ALogic.FixOf :=
    function(const AValue: TAtlasDebugValue; AIndex: Integer; out AFix: TAtlasUnavailableFix): Boolean
    begin
      Result := TAtlasUnavailableNote.FixOf(AValue, AIndex, AFix);
    end;
  ALogic.FixAllowed :=
    function(const AExpression, ALastExpression: string; const AExplanation: TAtlasUnavailableExplanation;
      AFix: TAtlasUnavailableFix): Boolean
    begin
      Result := TAtlasUnavailableNote.FixAllowed(AExpression, ALastExpression, AExplanation, AFix);
    end;
end;

function UnavailableLogic: TAtlasDebugUnavailableLogic;
begin
  Result := Default(TAtlasDebugUnavailableLogic);
  FillFacts(Result);
  FillNote(Result);
  FillFixes(Result);
end;

procedure UseUnavailableLogic;
begin
  TAtlasDebugUnavailableSlot.Use(UnavailableLogic);
end;

procedure ReleaseUnavailableLogic;
begin
  TAtlasDebugUnavailableSlot.Release;
end;

end.
