/// <summary>Bearbeiten der Projektoptionen (#3875): Sitzungen, Werteart, Prüfung und Aktionen für das
/// Fenster.</summary>
/// <remarks>Setzt den Vertrag über die Teile des Kerns um: Internals.Session (Schreiben, Journal, Überlagerung),
/// Internals.Values (Werteart, Eingabe) und Internals.Actions (Aktionen einer Zelle).</remarks>
unit Atlas.IDE.Build.ProjectOptions.Providers.Editing;

interface

uses
  Atlas.IDE.Build.ProjectOptions.Contract;

type
  /// <summary>Bearbeiten der Zellen; hält selbst keinen Stand.</summary>
  TAtlasProjectOptionsEditing = class(TInterfacedObject, IAtlasProjectOptionsEditing)
  public
    /// <inheritdoc/>
    function NewSession(const AStore: TAtlasProjectOptionsStore): IAtlasProjectOptionsSession;
    /// <inheritdoc/>
    function KindOf(const AName: string; AIsList: Boolean; const ASample: string): TAtlasOptionValueKind;
    /// <inheritdoc/>
    function Choices(const AName: string): TArray<string>;
    /// <inheritdoc/>
    function Normalize(AKind: TAtlasOptionValueKind; const AText, AName: string): string;
    /// <inheritdoc/>
    function Validate(AKind: TAtlasOptionValueKind; const AName, AText: string; out AAllowed: string): Boolean;
    /// <inheritdoc/>
    function Available(const AView: TAtlasProjectOptionsView; ARow, AColumn: Integer;
      const ASession: IAtlasProjectOptionsSession): TArray<TAtlasProjectOptionAction>;
    /// <inheritdoc/>
    function Offers(const AActions: TArray<TAtlasProjectOptionAction>; AAction: TAtlasProjectOptionAction): Boolean;
    /// <inheritdoc/>
    function Apply(const ASession: IAtlasProjectOptionsSession; const AView: TAtlasProjectOptionsView;
      ARow, AColumn: Integer; AAction: TAtlasProjectOptionAction; const AValue: string): Boolean;
  end;

implementation

uses
  Atlas.IDE.Build.ProjectOptions.Internals.Actions,
  Atlas.IDE.Build.ProjectOptions.Internals.Session,
  Atlas.IDE.Build.ProjectOptions.Internals.Values;

{ TAtlasProjectOptionsEditing }

function TAtlasProjectOptionsEditing.NewSession(const AStore: TAtlasProjectOptionsStore): IAtlasProjectOptionsSession;
begin
  Result := TAtlasProjectOptionsSession.Create(AStore);
end;

function TAtlasProjectOptionsEditing.KindOf(const AName: string; AIsList: Boolean;
  const ASample: string): TAtlasOptionValueKind;
begin
  Result := TAtlasProjectOptionValues.KindOf(AName, AIsList, ASample);
end;

function TAtlasProjectOptionsEditing.Choices(const AName: string): TArray<string>;
begin
  Result := TAtlasProjectOptionValues.Choices(AName);
end;

function TAtlasProjectOptionsEditing.Normalize(AKind: TAtlasOptionValueKind; const AText, AName: string): string;
begin
  Result := TAtlasProjectOptionValues.Normalize(AKind, AText, AName);
end;

function TAtlasProjectOptionsEditing.Validate(AKind: TAtlasOptionValueKind; const AName, AText: string;
  out AAllowed: string): Boolean;
begin
  Result := TAtlasProjectOptionValues.Validate(AKind, AName, AText, AAllowed);
end;

function TAtlasProjectOptionsEditing.Available(const AView: TAtlasProjectOptionsView; ARow, AColumn: Integer;
  const ASession: IAtlasProjectOptionsSession): TArray<TAtlasProjectOptionAction>;
begin
  Result := TAtlasProjectOptionActions.Available(AView, ARow, AColumn, ASession);
end;

function TAtlasProjectOptionsEditing.Offers(const AActions: TArray<TAtlasProjectOptionAction>;
  AAction: TAtlasProjectOptionAction): Boolean;
begin
  Result := TAtlasProjectOptionActions.Offers(AActions, AAction);
end;

function TAtlasProjectOptionsEditing.Apply(const ASession: IAtlasProjectOptionsSession;
  const AView: TAtlasProjectOptionsView; ARow, AColumn: Integer; AAction: TAtlasProjectOptionAction;
  const AValue: string): Boolean;
begin
  Result := TAtlasProjectOptionActions.Apply(ASession, AView, ARow, AColumn, AAction, AValue);
end;

end.
