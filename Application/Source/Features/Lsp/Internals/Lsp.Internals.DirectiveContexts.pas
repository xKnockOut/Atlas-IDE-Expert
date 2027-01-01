/// <summary>Kontexte für Direktiven und Compilerschalter eines Dokuments aus dem, was der Host dazu weiß.</summary>
/// <remarks>Die Herkunft der Symbole (.dproj, Projektoptionen, Vorgabe des Compilers) rechnet diese Unit; der Host
/// liefert
/// Projekt, Include-Pfade und Symbole (TLspDirectiveSource).</remarks>
unit Lsp.Internals.DirectiveContexts;

interface

uses
  Lsp.Contract.Editor,
  Lsp.Internals.CompilerSwitchAnswer,
  Lsp.Internals.ConditionalSymbols;

type
  /// <summary>Kontexte eines Dokuments für Hover, Vervollständigung und Compilerschalter.</summary>
  TDirectiveContexts = class
  public
    /// <summary>Kontext der bedingten Kompilierung für AUri (#102): Schalter "directives" aus ASettingsFor, Symbole mit
    /// Herkunft aus ASourceFor; sind beide Schalter aus, fragt er nicht nach den Symbolen.</summary>
    class function Conditional(const AUri: string; const ASettingsFor: TLspSettingsFunc;
      const ASourceFor: TLspDirectiveSourceFunc): TConditionalContext; static;
    /// <summary>Conditional als Rückruf je Dokument.</summary>
    class function ConditionalFor(const ASettingsFor: TLspSettingsFunc;
      const ASourceFor: TLspDirectiveSourceFunc): TConditionalContextFunc; static;
    /// <summary>Kontext der Compilerschalter für AUri mit ihrer Herkunft; ohne ASourceFor gelten nur die Vorgaben des
    /// Compilers.</summary>
    class function Switches(const AUri: string; const ASourceFor: TLspDirectiveSourceFunc): TCompilerSwitchContext;
      static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.CompilerSwitches,
  Atlas.Common.Pascal.IncludeFiles,
  Atlas.Common.Pascal.Preprocessor,
  Lsp.Internals.Directives.Settings;

/// <summary>Bedingte Symbole aus ADefines ohne Vorgaben des Compilers und ohne Schalterstände.</summary>
function OwnDefines(const ADefines, APredefined: TArray<string>): TArray<string>;
var
  mDefine: string;
begin
  Result := nil;
  for mDefine in ADefines do
  begin
    if (IndexText(mDefine, APredefined) < 0) and not TPascalPreprocessor.IsSwitchEntry(mDefine) then
    begin
      Result := Result + [mDefine];
    end;
  end;
end;

/// <summary>Vorgaben des Compilers für ASource.</summary>
function PredefinedOf(const ASource: TLspDirectiveSource): TArray<string>;
begin
  Result := TPascalPreprocessor.PredefinedSymbols(ASource.Project.Platform,
    TPascalPreprocessor.CompilerVersionFromDefines(ASource.Defines));
end;

/// <summary>Symbole aus ASource mit Herkunft; APredefined sind die Vorgaben des Compilers.</summary>
function SourcesOf(const ASource: TLspDirectiveSource; const APredefined: TArray<string>): TArray<TSymbolSource>;
begin
  Result := TConditionalSymbols.SourcesOf(OwnDefines(ASource.Defines, APredefined), ASource.Project.DefineOrigins,
    APredefined, ASource.Project.Platform);
end;

{ TDirectiveContexts }

class function TDirectiveContexts.Conditional(const AUri: string; const ASettingsFor: TLspSettingsFunc;
  const ASourceFor: TLspDirectiveSourceFunc): TConditionalContext;
var
  mSettings: TDirectiveSettings;
  mSource: TLspDirectiveSource;
begin
  mSettings := TDirectiveSettings.From(ASettingsFor(AUri));
  Result := TConditionalContext.Default;
  Result.CompletionEnabled := mSettings.Completion;
  Result.HoverEnabled := mSettings.Hover;
  Result.FileName := TDocumentUris.ToPath(AUri);
  if not (mSettings.Completion or mSettings.Hover) then
  begin
    Exit;
  end;
  mSource := ASourceFor(AUri);
  Result.ResolveInclude := TIncludeFiles.Resolver(mSource.IncludePaths, mSource.Encodings);
  Result.Declared := mSource.Declared;
  Result.HasDefines := mSource.HasDefines;
  if not Result.HasDefines then
  begin
    Exit;
  end;
  Result.Defines := mSource.Defines;
  Result.Config := mSource.Project.Config;
  Result.Platform := mSource.Project.Platform;
  Result.Sources := SourcesOf(mSource, PredefinedOf(mSource));
end;

class function TDirectiveContexts.ConditionalFor(const ASettingsFor: TLspSettingsFunc;
  const ASourceFor: TLspDirectiveSourceFunc): TConditionalContextFunc;
begin
  Result :=
    function(const AUri: string): TConditionalContext
    begin
      Result := Conditional(AUri, ASettingsFor, ASourceFor);
    end;
end;

class function TDirectiveContexts.Switches(const AUri: string;
  const ASourceFor: TLspDirectiveSourceFunc): TCompilerSwitchContext;
var
  mSource: TLspDirectiveSource;
  mPredefined: TArray<string>;
  mSymbol: TSymbolSource;
  mKind: TSwitchOriginKind;
begin
  Result := Default(TCompilerSwitchContext);
  if not Assigned(ASourceFor) then
  begin
    Exit;
  end;
  mSource := ASourceFor(AUri);
  Result.FileName := TDocumentUris.ToPath(AUri);
  Result.HasProject := mSource.HasProject;
  Result.ResolveInclude := TIncludeFiles.Resolver(mSource.IncludePaths, mSource.Encodings);
  Result.Declared := mSource.Declared;
  Result.Configuration := mSource.Project.Config;
  Result.Platform := mSource.Project.Platform;
  Result.Input.Properties := mSource.Project.Properties;
  if not mSource.HasDefines then
  begin
    Exit;
  end;
  Result.Input.Defines := mSource.Defines;
  mPredefined := PredefinedOf(mSource);
  for mSymbol in SourcesOf(mSource, mPredefined) do
  begin
    mKind := TSwitchOriginKind.Project;
    if IndexText(mSymbol.Name, mPredefined) >= 0 then
    begin
      mKind := TSwitchOriginKind.Default;
    end;
    Result.Input.DefineOrigins := Result.Input.DefineOrigins +
      [TSwitchDefineOrigin.Create(mSymbol.Name, TSwitchOrigin.Make(mKind, mSymbol.Origin))];
  end;
end;

end.
