
return {
	Input = Net.ToServer("SprintInput", { Sprint = false, Locked = false }),
	Stamina = Net.ToClients("SprintStamina", { Value = 1, Exhausted = false }),
}
