# Pasarela — Token y Smart Contracts

## Personalización del token (`PasarelaToken`)

- **Nombre y símbolo:** **Pasarela Credit (`PASCR`)**, un nombre y símbolo propios de la pasarela que evitan valores genéricos y reflejan su propósito operativo.
- **Decimales:** **18 decimales** (estándar por defecto de `ERC20`), elegidos por compatibilidad con billeteras/herramientas EVM, precisión en fracciones de token y coherencia con el estándar habitual de tokens en Solidity.
- **Suministro inicial y destinatario:** **1,000,000 `PASCR`** (`1_000_000 * 10 ** decimals()`) acuñados en el constructor hacia `initialOwner`, para que la cuenta operadora/tesorería inicial cuente con el suministro base desde el despliegue.
- **Función `mint`:** se decide **mantener `mint` (`onlyOwner`)** para poder emitir tokens adicionales ante necesidades operativas o de liquidez de la pasarela. Esto agrega un **riesgo de centralización e inflación** (o emisión indebida), ya que si la clave del `owner` se ve comprometida o se usa sin controles estrictos, pueden crearse nuevos tokens y diluir el suministro.
